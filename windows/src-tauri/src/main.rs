#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::process::{Child, Command};
use std::sync::Mutex;
use tauri::Manager;

struct ServerProcess(Mutex<Option<Child>>);

#[tauri::command]
fn get_app_info() -> serde_json::Value {
    serde_json::json!({
        "name": "咪咪 AI 人生档案",
        "version": "1.0.0",
        "platform": "windows-tauri"
    })
}

fn main() {
    tauri::Builder::default()
        .manage(ServerProcess(Mutex::new(None)))
        .setup(|app| {
            // Start local Node+SQLite backend sidecar if available
            let resource_dir = app.path().resource_dir().unwrap_or_default();
            let server_script = resource_dir.join("server").join("server.mjs");
            if server_script.exists() {
                if let Ok(child) = Command::new("node").arg(server_script).spawn() {
                    if let Some(state) = app.try_state::<ServerProcess>() {
                        *state.0.lock().unwrap() = Some(child);
                    }
                }
            }
            Ok(())
        })
        .on_window_event(|window, event| {
            if let tauri::WindowEvent::Destroyed = event {
                if let Some(state) = window.try_state::<ServerProcess>() {
                    if let Some(mut child) = state.0.lock().unwrap().take() {
                        let _ = child.kill();
                    }
                }
            }
        })
        .invoke_handler(tauri::generate_handler![get_app_info])
        .run(tauri::generate_context!())
        .expect("启动咪咪 AI 人生档案 Tauri 桌面端失败");
}
