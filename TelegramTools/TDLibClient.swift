import Foundation

struct TDError: Error { let code: Int; let message: String }

// All public methods and completions run on the main thread.
final class TDLibClient {
    private let client: UnsafeMutableRawPointer
    private let lock = NSLock()
    private var running = true
    private var counter = 0
    private var pending: [String: (Result<[String: Any], Error>) -> Void] = [:]
    var onUpdate: (([String: Any]) -> Void)?
    init() { client = td_json_client_create() }
    private var active: Bool {
        lock.lock(); defer { lock.unlock() }
        return running
    }
    func send(_ request: [String: Any], completion: ((Result<[String: Any], Error>) -> Void)? = nil) {
        guard active else {
            completion?(.failure(TDError(code: 499, message: "Подключение закрыто"))); return
        }
        var body = request
        counter += 1
        let key = "request-\(counter)"
        if let completion {
            body["@extra"] = key
            pending[key] = completion
        }
        do {
            let data = try JSONSerialization.data(withJSONObject: body)
            let text = String(decoding: data, as: UTF8.self)
            td_json_client_send(client, text)
        } catch {
            pending.removeValue(forKey: key)?(.failure(error)); return
        }
        if completion != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
                self?.pending.removeValue(forKey: key)?(.failure(TDError(code: 408, message: "Telegram не ответил за 60 секунд")))
            }
        }
    }
    func startReceiving() {
        let pointer = client
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            while active {
                guard let raw = td_json_client_receive(pointer, 1.0),
                      let object = try? JSONSerialization.jsonObject(with: Data(String(cString: raw).utf8)) as? [String: Any] else { continue }
                DispatchQueue.main.async { [weak self] in self?.dispatch(object) }
            }
            td_json_client_destroy(pointer)
        }
    }
    func stop() {
        lock.lock(); running = false; lock.unlock()
        let callbacks = Array(pending.values)
        pending.removeAll()
        for callback in callbacks { callback(.failure(CancellationError())) }
    }
    private func dispatch(_ object: [String: Any]) {
        guard active else { return }
        if let key = object["@extra"] as? String {
            guard let callback = pending.removeValue(forKey: key) else { return }
            if object["@type"] as? String == "error" {
                callback(.failure(TDError(code: object["code"] as? Int ?? 0, message: object["message"] as? String ?? "")))
            } else { callback(.success(object)) }
        } else { onUpdate?(object) }
    }
}
