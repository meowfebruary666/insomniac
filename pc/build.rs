fn main() {
    println!("cargo:rerun-if-changed=assets/icon.ico");
    #[cfg(windows)]
    if let Err(why) = winresource::WindowsResource::new().set_icon("assets/icon.ico").set("ProductName", "insomniac").set("FileDescription", "insomniac").compile() {
        println!("cargo:warning=no icon: {why}");
    }
}
