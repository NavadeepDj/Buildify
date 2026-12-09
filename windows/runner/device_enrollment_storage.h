#ifndef RUNNER_DEVICE_ENROLLMENT_STORAGE_H_
#define RUNNER_DEVICE_ENROLLMENT_STORAGE_H_

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

void HandleDeviceEnrollmentStorage(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

#endif  // RUNNER_DEVICE_ENROLLMENT_STORAGE_H_
