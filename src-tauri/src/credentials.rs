#[cfg(desktop)]
pub use keyring::{Entry, Error};
#[cfg(mobile)]
pub use keyring_core::{Entry, Error};

#[cfg(target_os = "android")]
#[no_mangle]
pub extern "system" fn Java_com_yeonsik_note_CredentialContext_initialize(
    env: jni::JNIEnv,
    caller: jni::objects::JObject,
    context: jni::objects::JObject,
) {
    android_native_keyring_store::Java_io_crates_keyring_Keyring_00024Companion_initializeNdkContext(
        env, caller, context,
    );
}

pub fn entry(service: &str, account: &str) -> Result<Entry, Error> {
    #[cfg(target_os = "ios")]
    {
        use keyring_core::api::CredentialStoreApi;
        apple_native_keyring_store::protected::Store::new()?.build(service, account, None)
    }
    #[cfg(target_os = "android")]
    {
        use keyring_core::api::CredentialStoreApi;
        android_native_keyring_store::Store::new()?.build(service, account, None)
    }
    #[cfg(desktop)]
    Entry::new(service, account)
}
