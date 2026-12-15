#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::process::{Child, Command};
use std::sync::Mutex;
use tauri::Manager;

#[cfg(target_os = "windows")]
use std::os::windows::process::CommandExt;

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
            let resource_dir = app.path().resource_dir().unwrap_or_default();
            let app_data_dir = app.path().app_data_dir().unwrap_or_default();
            let data_dir = app_data_dir.join("data");
            let _ = std::fs::create_dir_all(&data_dir);

            let server_script = resource_dir.join("server").join("server.mjs");
            let schema_dir = resource_dir.join("shared").join("schema");

            if server_script.exists() {
                let mut cmd = Command::new("node");
                cmd.arg(&server_script)
                    .env("MIMI_DATA_DIR", &data_dir)
                    .env("MIMI_SCHEMA_DIR", &schema_dir);
                #[cfg(target_os = "windows")]
                cmd.creation_flags(0x08000000); // CREATE_NO_WINDOW

                if let Ok(child) = cmd.spawn() {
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
