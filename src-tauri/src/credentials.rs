#[cfg(not(target_os = "ios"))]
pub use keyring::{Entry, Error};
#[cfg(target_os = "ios")]
pub use keyring_core::{Entry, Error};

pub fn entry(service: &str, account: &str) -> Result<Entry, Error> {
    #[cfg(target_os = "ios")]
    {
        use keyring_core::api::CredentialStoreApi;
        apple_native_keyring_store::protected::Store::new()?.build(service, account, None)
    }
    #[cfg(not(target_os = "ios"))]
    Entry::new(service, account)
}
