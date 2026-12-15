import { newId, nowIso } from './db.mjs';
import { decryptText } from './crypto.mjs';

const MODEL_SECRET_SALT = 'mimi-local-model-key-guard';

export function getActiveModel(db, modelId = null) {
  if (modelId) {
    const m = db.prepare('SELECT * FROM ai_models WHERE id = ?').get(modelId);
    if (m) return m;
  }
  return db.prepare('SELECT * FROM ai_models WHERE is_default = 1 LIMIT 1').get() ||
    db.prepare('SELECT * FROM ai_models LIMIT 1').get();
}

export function resolveApiKey(model, masterKey = MODEL_SECRET_SALT) {
  if (!model || !model.api_key_encrypted) return '';
  try {
    return decryptText(model.api_key_encrypted, masterKey);
  } catch {
    return model.api_key_encrypted;
  }
}

export async function callLLM(db, { taskType, systemPrompt, userPrompt, modelId = null, includesPrivate = false }) {
  const model = getActiveModel(db, modelId);
  if (!model) {
    return { ok: false, offline: true, reason: '未配置任何 AI 模型', text: '' };
  }

  if (includesPrivate && model.provider !== 'ollama' && model.provider !== 'local' && !model.allow_private_data) {
    return {
      ok: false,
      offline: true,
      reason: '当前云端模型未授权访问私密记录，请在 AI 设置中开启或切换至本地 Ollama 模型',
      text: '',
    };
  }

  const apiKey = resolveApiKey(model);
  if ((model.provider === 'deepseek' || model.provider === 'openai_compat') && !apiKey) {
    return {
      ok: false,
      offline: true,
      reason: `模型 ${model.name} 尚未配置 API Key，已自动使用本地离线分析`,
      text: '',
    };
  }

  const endpoint = `${model.base_url.replace(/\/$/, '')}/chat/completions`;
  const started = Date.now();
  let lastError = null;

  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          ...(apiKey ? { Authorization: `Bearer ${apiKey}` } : {}),
        },
        body: JSON.stringify({
          model: model.model_id,
          messages: [
            { role: 'system', content: systemPrompt },
            { role: 'user', content: userPrompt },
          ],
          temperature: 0.3,
        }),
        signal: AbortSignal.timeout(45000),
      });

      if (!res.ok) {
        const errBody = await res.text();
        throw new Error(`HTTP ${res.status}: ${errBody.slice(0, 300)}`);
      }

      const data = await res.json();
      const text = data.choices?.[0]?.message?.content || '';
      const usage = data.usage || {};
      const promptTokens = usage.prompt_tokens || 0;
      const completionTokens = usage.completion_tokens || 0;
      // DeepSeek approximate pricing: ~$0.14/1M input, ~$0.28/1M output
      const costUsd = model.provider === 'ollama' ? 0 : (promptTokens * 0.14 + completionTokens * 0.28) / 1_000_000;

      db.prepare(`
        INSERT INTO ai_call_logs (id, model_id, task_type, prompt_tokens, completion_tokens, estimated_cost_usd, latency_ms, status, error_message, created_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, 'success', '', ?)
      `).run(newId(), model.id, taskType, promptTokens, completionTokens, costUsd, Date.now() - started, nowIso());

      return { ok: true, offline: false, modelName: model.name, text, usage };
    } catch (err) {
      lastError = err;
      if (attempt < 2) {
        await new Promise((r) => setTimeout(r, 600 * (attempt + 1)));
      }
    }
  }

  db.prepare(`
    INSERT INTO ai_call_logs (id, model_id, task_type, prompt_tokens, completion_tokens, estimated_cost_usd, latency_ms, status, error_message, created_at)
    VALUES (?, ?, ?, 0, 0, 0, ?, 'failed', ?, ?)
  `).run(newId(), model.id, taskType, Date.now() - started, String(lastError?.message || lastError), nowIso());

  return {
    ok: false,
    offline: true,
    reason: `AI 调用失败 (${lastError?.message || '网络不可达'})，已回退至本地离线分析`,
    text: '',
  };
}

export async function organizeRecord(db, record) {
  const prompt = `请分析以下个人生活记录，并严格以 JSON 格式返回整理建议（不要修改原文）：
记录类型: ${record.record_type}
发生时间: ${record.occurred_at}
地点: ${record.location_name || '未填写'}
标题: ${record.title || '无'}
正文: ${record.content || '无'}

请返回 JSON 对象，字段如下:
{
  "generated_title": "建议标题(15字以内)",
  "summary": "一句话摘要(50字以内)",
  "suggested_category": "日常|工作|家庭|健康|财务|旅行|灵感|学习",
  "suggested_tags": ["标签1", "标签2"],
  "extracted_location": "识别到的地点或空字符串",
  "extracted_time": "识别到的时间描述或空字符串"
}`;

  const llm = await callLLM(db, {
    taskType: 'auto_organize',
    systemPrompt: '你是咪咪 AI 人生档案的私人整理助手，只输出合法 JSON。',
    userPrompt: prompt,
    includesPrivate: Boolean(record.is_private),
  });

  let parsed = null;
  if (llm.ok) {
    try {
      const match = llm.text.match(/\{[\s\S]*\}/);
      if (match) parsed = JSON.parse(match[0]);
    } catch {
      parsed = null;
    }
  }

  // Offline deterministic fallback if LLM unavailable
  if (!parsed) {
    const content = (record.content || record.title || '').trim();
    const categoryMap = {
      work: '工作',
      family: '家庭',
      expense: '财务',
      exercise: '健康',
      diet: '健康',
      sleep: '健康',
      inspiration: '灵感',
    };
    const tags = [];
    if (record.location_name) tags.push(record.location_name);
    if (record.mood) tags.push(record.mood);
    if (content.includes('运动') || content.includes('跑步')) tags.push('运动');
    if (content.includes('家人') || content.includes('妈妈') || content.includes('爸爸')) tags.push('家人');
    parsed = {
      generated_title: record.title || (content ? content.slice(0, 16) : `${record.record_type} 记录`),
      summary: content ? content.slice(0, 60) : '本地离线摘要（未配置云端 API）',
      suggested_category: categoryMap[record.record_type] || record.category || '日常',
      suggested_tags: [...new Set(tags)],
      extracted_location: record.location_name || '',
      extracted_time: record.occurred_at || '',
    };
  }

  const now = nowIso();
  const id = newId();
  db.prepare(`
    INSERT INTO ai_annotations (
      id, target_type, target_id, summary, generated_title, suggested_category,
      suggested_tags_json, suggested_people_json, extracted_location, extracted_time,
      model_name, confidence, user_confirmed, created_at, updated_at
    ) VALUES (?, 'record', ?, ?, ?, ?, ?, '[]', ?, ?, ?, ?, 0, ?, ?)
  `).run(
    id,
    record.id,
    parsed.summary || '',
    parsed.generated_title || '',
    parsed.suggested_category || '',
    JSON.stringify(parsed.suggested_tags || []),
    parsed.extracted_location || '',
    parsed.extracted_time || '',
    llm.ok ? llm.modelName : 'local_offline_rule',
    llm.ok ? 0.85 : 0.6,
    now,
    now
  );

  return db.prepare('SELECT * FROM ai_annotations WHERE id = ?').get(id);
}

export async function answerLifeQuestion(db, question) {
  // Gather grounded context from SQLite
  const keywords = question
    .replace(/[？?！!，,。.\s]+/g, ' ')
    .split(' ')
    .filter((w) => w.length >= 2)
    .slice(0, 5);

  let candidateRecords = [];
  if (keywords.length > 0) {
    const likePattern = `%${keywords[0]}%`;
    candidateRecords = db
      .prepare(
        `SELECT id, record_type, title, content, occurred_at, location_name, category, mood
         FROM records WHERE deleted_at IS NULL AND is_private = 0
         AND (title LIKE ? OR content LIKE ? OR location_name LIKE ? OR category LIKE ?)
         ORDER BY occurred_at DESC LIMIT 15`
      )
      .all(likePattern, likePattern, likePattern, likePattern);
  }
  if (candidateRecords.length < 5) {
    const recent = db
      .prepare(
        `SELECT id, record_type, title, content, occurred_at, location_name, category, mood
         FROM records WHERE deleted_at IS NULL AND is_private = 0
         ORDER BY occurred_at DESC LIMIT 12`
      )
      .all();
    const seen = new Set(candidateRecords.map((r) => r.id));
    for (const r of recent) {
      if (!seen.has(r.id)) candidateRecords.push(r);
    }
  }

  const healthRecent = db
    .prepare('SELECT metric_type, value_num, value_num2, unit, recorded_at FROM health_metrics WHERE deleted_at IS NULL ORDER BY recorded_at DESC LIMIT 10')
    .all();
  const financeRecent = db
    .prepare('SELECT tx_type, amount, category, merchant, occurred_at FROM finance_transactions WHERE deleted_at IS NULL ORDER BY occurred_at DESC LIMIT 10')
    .all();
  const memories = db
    .prepare('SELECT memory_type, title, content FROM ai_memories WHERE deleted_at IS NULL ORDER BY updated_at DESC LIMIT 10')
    .all();

  const contextText = JSON.stringify(
    { records: candidateRecords, health: healthRecent, finance: financeRecent, memories },
    null,
    2
  );

  const llm = await callLLM(db, {
    taskType: 'life_qa',
    systemPrompt:
      '你是咪咪 AI 人生大脑。回答用户问题时必须严格依据提供的真实记录数据，明确引用记录日期和内容，区分【客观事实】与【AI推测】，不得编造不存在的记录。',
    userPrompt: `用户问题：${question}\n\n以下是检索到的真实人生档案数据：\n${contextText}`,
    includesPrivate: false,
  });

  let answer = llm.text;
  if (!llm.ok) {
    if (candidateRecords.length === 0 && healthRecent.length === 0 && financeRecent.length === 0) {
      answer = `【离线检索结果】当前档案中暂无与“${question}”相关的记录。你可以先在“记录中心”添加生活记录，或配置 DeepSeek / 本地 Ollama 模型以获得更深入的语义问答。\n（${llm.reason}）`;
    } else {
      const lines = candidateRecords.slice(0, 5).map(
        (r) => `- [${r.occurred_at.slice(0, 10)}] (${r.category}) ${r.title || r.record_type}: ${(r.content || '').slice(0, 80)}`
      );
      answer = `【客观事实（本地离线检索）】\n共检索到 ${candidateRecords.length} 条相关记录：\n${lines.join('\n') || '暂无文本记录'}\n\n【说明】当前未连接外部 AI 模型（${llm.reason}），以上为基于 SQLite 真实记录的直接汇总。`;
    }
  }

  const citedIds = candidateRecords.map((r) => r.id);
  const sessionId = newId();
  db.prepare(`
    INSERT INTO ai_qa_sessions (id, question, answer, cited_record_ids_json, facts_vs_inference_json, model_name, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(
    sessionId,
    question,
    answer,
    JSON.stringify(citedIds),
    JSON.stringify({ cited_count: citedIds.length, offline: !llm.ok }),
    llm.ok ? llm.modelName : 'local_offline_search',
    nowIso()
  );

  return db.prepare('SELECT * FROM ai_qa_sessions WHERE id = ?').get(sessionId);
}

export async function runProactiveObserver(db) {
  const insights = [];
  const now = nowIso();

  // 1. Check unorganized records
  const unorganized = db
    .prepare(
      `SELECT r.id, r.title, r.occurred_at FROM records r
       LEFT JOIN ai_annotations a ON a.target_type = 'record' AND a.target_id = r.id
       WHERE r.deleted_at IS NULL AND a.id IS NULL LIMIT 20`
    )
    .all();
  if (unorganized.length >= 3) {
    insights.push({
      type: 'unorganized_records',
      title: `有 ${unorganized.length} 条记录尚未整理`,
      evidence: `检测到 ${unorganized.length} 条近期记录还没有 AI 摘要与标签整理，建议一键整理。`,
      cited: unorganized.map((r) => r.id),
      is_inference: 0,
    });
  }

  // 2. Check duplicate media files
  const dups = db
    .prepare(
      `SELECT sha256, COUNT(*) as cnt, GROUP_CONCAT(id) as ids FROM media_assets
       WHERE deleted_at IS NULL GROUP BY sha256 HAVING cnt > 1`
    )
    .all();
  if (dups.length > 0) {
    insights.push({
      type: 'duplicate_files',
      title: `发现 ${dups.length} 组重复媒体文件`,
      evidence: `通过 SHA-256 哈希比对，发现 ${dups.length} 组完全相同的媒体文件，可前往媒体记忆库清理以节省空间。`,
      cited: [],
      is_inference: 0,
    });
  }

  // 3. Check upcoming anniversaries/birthdays within 14 days
  const people = db.prepare('SELECT id, name, birthday, anniversary FROM people WHERE deleted_at IS NULL').all();
  const todayMmDd = now.slice(5, 10);
  for (const p of people) {
    if (p.birthday && p.birthday.slice(5, 10) >= todayMmDd) {
      const bMmDd = p.birthday.slice(5, 10);
      if (bMmDd <= addDaysMmDd(14)) {
        insights.push({
          type: 'anniversary',
          title: `即将到来：${p.name} 的生日 (${bMmDd})`,
          evidence: `人物档案中记录了 ${p.name} 的生日为 ${p.birthday}，请注意提前准备。`,
          cited: [p.id],
          is_inference: 0,
        });
      }
    }
  }

  // 4. Check stalled goals (active with 0% progress and updated > 14 days ago)
  const stalled = db
    .prepare(`SELECT id, title FROM goals WHERE deleted_at IS NULL AND status = 'active' AND progress_pct < 10 AND updated_at < datetime('now', '-14 days')`)
    .all();
  if (stalled.length > 0) {
    insights.push({
      type: 'goal_stalled',
      title: `${stalled.length} 个目标近期停滞`,
      evidence: `目标「${stalled.map((g) => g.title).join('、')}」已超过 14 天未更新进度。`,
      cited: stalled.map((g) => g.id),
      is_inference: 1,
    });
  }

  // 5. Check last backup time
  const lastBackupRow = db.prepare("SELECT value FROM app_settings WHERE key = 'last_backup_at'").get();
  if (!lastBackupRow || !lastBackupRow.value) {
    insights.push({
      type: 'backup_reminder',
      title: '尚未创建加密备份',
      evidence: '系统尚未检测到本地加密备份记录，建议定期在“我的 -> 备份与恢复”中导出加密备份。',
      cited: [],
      is_inference: 0,
    });
  }

  const insert = db.prepare(`
    INSERT INTO observer_insights (id, insight_type, title, evidence_summary, cited_record_ids_json, is_inference, status, created_at)
    VALUES (?, ?, ?, ?, ?, ?, 'new', ?)
  `);

  const created = [];
  for (const ins of insights) {
    const existing = db
      .prepare(`SELECT id FROM observer_insights WHERE title = ? AND status = 'new'`)
      .get(ins.title);
    if (!existing) {
      const id = newId();
      insert.run(id, ins.type, ins.title, ins.evidence, JSON.stringify(ins.cited), ins.is_inference, now);
      created.push({ id, ...ins });
    }
  }
  return created;
}

function addDaysMmDd(days) {
  const d = new Date(Date.now() + days * 86400000);
  return d.toISOString().slice(5, 10);
}
