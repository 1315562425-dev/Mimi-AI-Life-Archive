#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::fs::OpenOptions;
use std::net::TcpStream;
use std::path::PathBuf;
use std::process::{Child, Command, Stdio};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use tauri::Manager;

#[cfg(target_os = "windows")]
use std::os::windows::process::CommandExt;

struct ServerProcess(Mutex<Option<Child>>);

fn find_node_binary() -> String {
    let candidates = [
        "node",
        r"C:\Program Files\nodejs\node.exe",
        r"C:\Program Files (x86)\nodejs\node.exe",
    ];
    for c in candidates {
        if c == "node" {
            if Command::new("node").arg("-v").output().is_ok() {
                return "node".to_string();
            }
        } else if PathBuf::from(c).exists() {
            return c.to_string();
        }
    }
    "node".to_string()
}

fn wait_for_port(addr: &str, timeout_ms: u64) -> bool {
    let start = Instant::now();
    while start.elapsed() < Duration::from_millis(timeout_ms) {
        if TcpStream::connect(addr).is_ok() {
            return true;
        }
        std::thread::sleep(Duration::from_millis(120));
    }
    false
}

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
            let log_path = app_data_dir.join("tauri-server.log");

            if server_script.exists() && TcpStream::connect("127.0.0.1:19527").is_err() {
                let node_bin = find_node_binary();
                let mut cmd = Command::new(node_bin);
                cmd.arg(&server_script)
                    .env("MIMI_DATA_DIR", &data_dir)
                    .env("MIMI_SCHEMA_DIR", &schema_dir);

                if let Ok(log_file) = OpenOptions::new().create(true).append(true).open(&log_path) {
                    if let Ok(err_file) = log_file.try_clone() {
                        cmd.stdout(Stdio::from(log_file)).stderr(Stdio::from(err_file));
                    }
                }

                #[cfg(target_os = "windows")]
                cmd.creation_flags(0x08000000); // CREATE_NO_WINDOW

                if let Ok(child) = cmd.spawn() {
                    if let Some(state) = app.try_state::<ServerProcess>() {
                        *state.0.lock().unwrap() = Some(child);
                    }
                    wait_for_port("127.0.0.1:19527", 2500);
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
