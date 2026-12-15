import crypto from 'node:crypto';

const MAGIC = 'MIMI_BACKUP_V1';

export function deriveKey(password, salt) {
  return crypto.pbkdf2Sync(password, salt, 100000, 32, 'sha256');
}

export function encryptText(plainText, password) {
  const salt = crypto.randomBytes(16);
  const iv = crypto.randomBytes(12);
  const key = deriveKey(password, salt);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const encrypted = Buffer.concat([cipher.update(plainText, 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return JSON.stringify({
    v: 1,
    salt: salt.toString('base64'),
    iv: iv.toString('base64'),
    tag: tag.toString('base64'),
    data: encrypted.toString('base64'),
  });
}

export function decryptText(payloadJson, password) {
  const payload = JSON.parse(payloadJson);
  const salt = Buffer.from(payload.salt, 'base64');
  const iv = Buffer.from(payload.iv, 'base64');
  const tag = Buffer.from(payload.tag, 'base64');
  const data = Buffer.from(payload.data, 'base64');
  const key = deriveKey(password, salt);
  const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv);
  decipher.setAuthTag(tag);
  return Buffer.concat([decipher.update(data), decipher.final()]).toString('utf8');
}

export function createEncryptedBackup(bundleObject, password) {
  const json = JSON.stringify(bundleObject);
  const sha256 = crypto.createHash('sha256').update(json).digest('hex');
  const envelope = JSON.stringify({ magic: MAGIC, sha256, created_at: new Date().toISOString(), payload: bundleObject });
  return encryptText(envelope, password);
}

export function parseEncryptedBackup(encryptedText, password) {
  const plain = decryptText(encryptedText, password);
  const envelope = JSON.parse(plain);
  if (envelope.magic !== MAGIC) {
    throw new Error('无效的备份文件格式');
  }
  const actualHash = crypto.createHash('sha256').update(JSON.stringify(envelope.payload)).digest('hex');
  if (actualHash !== envelope.sha256) {
    throw new Error('备份文件完整性校验失败 (SHA-256 不匹配)');
  }
  return envelope.payload;
}
