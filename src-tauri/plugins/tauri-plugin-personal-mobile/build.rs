fn main() {
    // swift-rs 1.0.7 emits host SwiftPM arguments and assumes its native output layout.
    // Keep this compatibility layer local to the iOS plugin's build process.
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("ios") {
        let shim = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("swift-tools");
        let path = std::env::var_os("PATH").expect("missing PATH");
        let paths = std::iter::once(shim).chain(std::env::split_paths(&path));
        std::env::set_var("PATH", std::env::join_paths(paths).expect("invalid Swift tool path"));
        println!("cargo:rerun-if-changed=swift-tools/swift");
    }
    tauri_plugin::Builder::new(&[
        "permission",
        "request_permission",
        "pending",
        "schedule",
        "cancel",
        "pick_vault",
        "share_markdown",
        "take_quick_capture",
        "set_tab_bar",
    ])
    .ios_path("ios")
    .build();
}
