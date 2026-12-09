#include "device_enrollment_storage.h"

#include <windows.h>
#include <wincred.h>

#include <optional>
#include <string>
#include <variant>

namespace {

const std::string* GetString(const flutter::EncodableMap& arguments,
                             const char* key) {
  const auto found = arguments.find(flutter::EncodableValue(key));
  return found == arguments.end() ? nullptr
                                  : std::get_if<std::string>(&found->second);
}

bool ReadCredential(const std::wstring& target,
                    std::optional<std::string>& value) {
  PCREDENTIALW credential = nullptr;
  if (!CredReadW(target.c_str(), CRED_TYPE_GENERIC, 0, &credential)) {
    return GetLastError() == ERROR_NOT_FOUND;
  }
  if (credential->CredentialBlobSize > 0) {
    value.emplace(reinterpret_cast<char*>(credential->CredentialBlob),
                  credential->CredentialBlobSize);
  }
  CredFree(credential);
  return value.has_value();
}

// Serialize the check and update for the same installation across app windows.
class CredentialLock {
 public:
  explicit CredentialLock(const std::wstring& name)
      : handle_(CreateMutexW(nullptr, FALSE, name.c_str())) {
    if (handle_) {
      const DWORD result = WaitForSingleObject(handle_, 1000);
      held_ = result == WAIT_OBJECT_0 || result == WAIT_ABANDONED;
    }
  }

  ~CredentialLock() {
    if (held_) ReleaseMutex(handle_);
    if (handle_) CloseHandle(handle_);
  }

  bool held() const { return held_; }

 private:
  HANDLE handle_;
  bool held_ = false;
};

}  // namespace

void HandleDeviceEnrollmentStorage(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto& method = call.method_name();
  if (method != "read" && method != "write" && method != "delete") {
    result->NotImplemented();
    return;
  }
  const auto* arguments = call.arguments()
      ? std::get_if<flutter::EncodableMap>(call.arguments())
      : nullptr;
  const auto* scope = arguments ? GetString(*arguments, "scope") : nullptr;
  if (!scope || scope->empty() || scope->size() > 220 ||
      scope->find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789._-") !=
          std::string::npos) {
    result->Error("invalid_scope", "Invalid enrollment scope.");
    return;
  }
  const std::wstring suffix(scope->begin(), scope->end());
  std::wstring target = L"Buildify.DeviceEnrollment.v1." + suffix;
  const auto fail = [&] {
    result->Error("storage_failed", "Device credential storage is unavailable.");
  };
  CredentialLock lock(L"Local\\" + target);
  std::optional<std::string> current;
  if (!lock.held() || !ReadCredential(target, current)) {
    fail();
    return;
  }
  if (method == "read") {
    if (current) {
      result->Success(flutter::EncodableValue(*current));
    } else {
      result->Success();
    }
    return;
  }
  const auto* expected = GetString(*arguments, "expected");
  const auto* value = GetString(*arguments, "value");
  const bool unchanged = expected ? current == *expected : !current;
  if (method == "delete") {
    if (current && (!unchanged || !CredDeleteW(target.c_str(), CRED_TYPE_GENERIC, 0))) {
      fail();
      return;
    }
  } else {
    if (!value || value->empty() || value->size() > CRED_MAX_CREDENTIAL_BLOB_SIZE ||
        (!unchanged && current != *value)) {
      fail();
      return;
    }
    if (current != *value) {
      CREDENTIALW credential{};
      credential.Type = CRED_TYPE_GENERIC;
      credential.TargetName = target.data();
      credential.Persist = CRED_PERSIST_LOCAL_MACHINE;
      // CredWriteW takes a mutable pointer but only reads the blob.
      credential.CredentialBlob = reinterpret_cast<LPBYTE>(const_cast<char*>(value->data()));
      credential.CredentialBlobSize = static_cast<DWORD>(value->size());
      if (!CredWriteW(&credential, 0)) {
        fail();
        return;
      }
    }
  }
  result->Success();
}
