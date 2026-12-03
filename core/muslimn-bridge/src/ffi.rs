//! The C ABI. This file holds all of the workspace's `unsafe`; it only moves strings across the
//! boundary and delegates everything else to safe code.

#![allow(unsafe_code)]

use std::ffi::{CStr, CString, c_char};

/// Runs one JSON request.
///
/// `request` must be a NUL-terminated UTF-8 string. Returns a newly allocated NUL-terminated JSON
/// string that the caller must release with [`muslimn_free`]. Returns null only if `request` is null.
///
/// # Safety
///
/// `request` must be null or point to a valid NUL-terminated string that stays alive for the call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn muslimn_call(request: *const c_char) -> *mut c_char {
    if request.is_null() {
        return std::ptr::null_mut();
    }
    // SAFETY: the caller guarantees `request` is a valid NUL-terminated string (see above).
    let bytes = unsafe { CStr::from_ptr(request) }.to_bytes();
    let answer = match std::str::from_utf8(bytes) {
        Ok(text) => crate::call(text),
        Err(_) => {
            r#"{"error":{"code":"bad_request","message":"request is not valid UTF-8"}}"#.to_owned()
        }
    };
    // A JSON string produced by serde_json never contains an interior NUL.
    CString::new(answer).map_or(std::ptr::null_mut(), CString::into_raw)
}

/// Releases a string returned by [`muslimn_call`].
///
/// # Safety
///
/// `ptr` must be null or a pointer returned by [`muslimn_call`] that has not been freed yet.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn muslimn_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        // SAFETY: the caller guarantees `ptr` came from `CString::into_raw` in `muslimn_call`.
        drop(unsafe { CString::from_raw(ptr) });
    }
}
