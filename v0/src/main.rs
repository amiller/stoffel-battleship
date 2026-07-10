use stoffel::prelude::*;

#[allow(dead_code, unused_mut, unused_variables)]
mod stoffel_bindings {
    include!(concat!(env!("OUT_DIR"), "/stoffel_bindings.rs"));
}

#[tokio::main]
async fn main() -> stoffel::Result<()> {
    let result = Stoffel::compile_file("src/main.stfl")?
        .manifest::<stoffel_bindings::ProgramManifest>()
        .parties(5)
        .threshold(1)
        // Load named function inputs from JSON, CSV, or TXT when your program takes parameters.
        // Examples:
        //   inputs.json: {"a": 40, "b": 2}
        //   inputs.csv:  a,b\n40,2
        //   inputs.txt:  a=40\nb=2
        // .with_input_file("inputs.json")?
        // Load ClientStore values for no-argument MPC programs with:
        // .with_client_input_file("client-inputs.json")?
        .execute_local()
        .await?;

    println!("{}", result[0]);
    Ok(())
}
