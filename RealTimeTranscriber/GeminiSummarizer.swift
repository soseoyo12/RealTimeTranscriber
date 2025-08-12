import Foundation

struct GeminiSummarizer {
    let apiKey: String

    func summarize(text: String, language: String = "ko") async throws -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)") else {
            throw NSError(domain: "Gemini", code: -1, userInfo: [NSLocalizedDescriptionKey: "잘못된 URL"])
        }
        let langLabel = (language == "ko" ? "한국어" : language)
        // Keep request within reasonable size limits
        let maxChars = 12000
        let clipped = text.count > maxChars ? String(text.suffix(maxChars)) : text
        let prompt = "다음 내용은 음성 전사본이라 오탈자와 비문, 맥락 단절이 있을 수 있습니다. 맥락을 추론해 자연스럽게 교정한 뒤, 핵심만 \(langLabel)로 3~5개의 불릿으로 요약하세요. 고유명사/숫자는 보존하고 불필요한 중복은 제거하세요.\n\n전사본:\n" + clipped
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
            throw NSError(domain: "Gemini", code: -2, userInfo: [NSLocalizedDescriptionKey: "요약 실패: \(msg)"])
        }
        // Parse minimal JSON path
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
