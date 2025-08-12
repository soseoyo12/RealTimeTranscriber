import Foundation

struct GeminiCorrector {
    let apiKey: String

    func correct(text: String, language: String = "ko") async throws -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)") else {
            throw NSError(domain: "Gemini", code: -1, userInfo: [NSLocalizedDescriptionKey: "잘못된 URL"])
        }
        let langLabel = (language == "ko" ? "한국어" : language)
        // Limit payload for latency/stability
        let maxChars = 8000
        let clipped = text.count > maxChars ? String(text.suffix(maxChars)) : text
        let prompt = "다음은 실시간 음성 전사본입니다. 오탈자, 비문, 맥락 단절이 있을 수 있습니다. 맥락을 추론하여 자연스럽게 교정하세요. 불필요한 반복은 제거하고, 문장부호를 적절히 보완하세요. 결과는 \(langLabel)로 된 교정된 전사문만 출력하세요. 다른 설명이나 포맷은 포함하지 마세요.\n\n전사본:\n" + clipped
        let body: [String: Any] = [
            "contents": [[
                "role": "user",
                "parts": [["text": prompt]]
            ]]
        ]
        let data = try JSONSerialization.data(withJSONObject: body)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = data

        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: respData, encoding: .utf8) ?? ""
            throw NSError(domain: "Gemini", code: -2, userInfo: [NSLocalizedDescriptionKey: "교정 실패: \(msg)"])
        }
        if let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
           let candidates = json["candidates"] as? [[String: Any]],
           let content = candidates.first?["content"] as? [String: Any],
           let parts = content["parts"] as? [[String: Any]],
           let text = parts.first?["text"] as? String {
            return text
        }
        return ""
    }
}
