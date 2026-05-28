import Foundation

class OpenAITranscriptionManager {
    func transcribe(
        audioURL: URL,
        model: String,
        apiKey: String,
        completion: @escaping (String?) -> Void
    ) {
        guard let url = URL(string: "https://api.openai.com/v1/audio/transcriptions") else {
            cleanup(audioURL)
            completion(nil)
            return
        }

        do {
            let audioData = try Data(contentsOf: audioURL)
            let boundary = "VoicePasteBoundary-\(UUID().uuidString)"
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.httpBody = multipartBody(
                boundary: boundary,
                fields: [
                    "model": model,
                    "response_format": "text"
                ],
                fileField: "file",
                fileName: audioURL.lastPathComponent,
                mimeType: "audio/wav",
                fileData: audioData
            )

            URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
                defer { self?.cleanup(audioURL) }

                if let error = error {
                    print("OpenAITranscriptionManager: request failed — \(error)")
                    completion(nil)
                    return
                }

                guard let httpResponse = response as? HTTPURLResponse else {
                    print("OpenAITranscriptionManager: missing HTTP response")
                    completion(nil)
                    return
                }

                guard (200..<300).contains(httpResponse.statusCode),
                      let data = data,
                      let text = String(data: data, encoding: .utf8)
                else {
                    let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                    print("OpenAITranscriptionManager: API error \(httpResponse.statusCode) \(body)")
                    completion(nil)
                    return
                }

                completion(text.trimmingCharacters(in: .whitespacesAndNewlines))
            }.resume()
        } catch {
            print("OpenAITranscriptionManager: failed to read audio — \(error)")
            cleanup(audioURL)
            completion(nil)
        }
    }

    private func multipartBody(
        boundary: String,
        fields: [String: String],
        fileField: String,
        fileName: String,
        mimeType: String,
        fileData: Data
    ) -> Data {
        var body = Data()

        for (name, value) in fields {
            body.appendString("--\(boundary)\r\n")
            body.appendString("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
            body.appendString("\(value)\r\n")
        }

        body.appendString("--\(boundary)\r\n")
        body.appendString("Content-Disposition: form-data; name=\"\(fileField)\"; filename=\"\(fileName)\"\r\n")
        body.appendString("Content-Type: \(mimeType)\r\n\r\n")
        body.append(fileData)
        body.appendString("\r\n")
        body.appendString("--\(boundary)--\r\n")

        return body
    }

    private func cleanup(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}

private extension Data {
    mutating func appendString(_ string: String) {
        append(Data(string.utf8))
    }
}
