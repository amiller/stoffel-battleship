use std::path::PathBuf;

fn main() -> std::result::Result<(), Box<dyn std::error::Error>> {
    println!("cargo:rerun-if-changed=src/main.stfl");

    let out_file = PathBuf::from(std::env::var("OUT_DIR")?).join("stoffel_bindings.rs");
    stoffel_bindgen::generate_bindings_from_source(
        "src/main.stfl",
        out_file,
        stoffel_bindgen::BindingsConfig::default(),
    )?;

    Ok(())
}
