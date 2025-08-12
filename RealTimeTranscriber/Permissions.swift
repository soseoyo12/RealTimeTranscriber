import Foundation
import AVFoundation
import Speech

enum PermissionsError: Error, LocalizedError {
    case microphoneDenied
    case speechDenied

    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "마이크 접근 권한이 필요합니다. 시스템 환경설정 > 보안 및 개인정보 보호에서 권한을 허용해주세요."
        case .speechDenied:
            return "음성 인식 권한이 필요합니다. 시스템 환경설정 > 보안 및 개인정보 보호에서 권한을 허용해주세요."
        }
    }
}

struct Permissions {
    static func requestMicrophone() async throws {
        let granted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                continuation.resume(returning: allowed)
            }
        }
        if granted == false { throw PermissionsError.microphoneDenied }
    }

    static func requestSpeech() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            SFSpeechRecognizer.requestAuthorization { status in
                switch status {
                case .authorized:
                    continuation.resume()
                case .denied, .restricted, .notDetermined:
                    continuation.resume(throwing: PermissionsError.speechDenied)
                @unknown default:
                    continuation.resume(throwing: PermissionsError.speechDenied)
                }
            }
        }
    }
}
