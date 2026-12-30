import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct AlarmAPITests {
    @Test func syncSendsEveryAlarmWithTheFieldsTheServerAccepts() async throws {
        let captured = LockIsolated<APIRequest?>(nil)
        let alarm = Alarm(hour: 7, minute: 30, repeatDays: [.monday], label: "Gym", sound: .birds)

        try await withDependencies {
            $0[APIClient.self].send = { request in
                captured.setValue(request)
                return Data(#"{"data": []}"#.utf8)
            }
        } operation: {
            try await AlarmAPI.liveValue.sync([alarm])
        }

        let request = try #require(captured.value)
        #expect(request.method == .put)
        #expect(request.path == "alarms")
        #expect(request.expectedStatus == 200)
        let body =
            try JSONSerialization.jsonObject(with: #require(request.body))
                as? [String: [[String: Any]]]
        let sent = try #require(body?["alarms"]?.first)
        // The server rejects unknown fields, so this list must match its AlarmRequest.
        #expect(
            Set(sent.keys) == [
                "id", "hour", "minute", "repeatDays", "label", "sound", "snoozeEnabled",
                "isEnabled",
            ]
        )
        #expect(sent["id"] as? String == alarm.id.uuidString)
        #expect(sent["repeatDays"] as? [String] == ["monday"])
    }

    @Test func listDecodesTheBackup() async throws {
        let response = Data(
            #"""
            {"data": [{
                "id": "c70ed2eb-5b03-4c4a-9a7f-adcb5b90e425", "hour": 7, "minute": 30, "isRepeating": true,
                "repeatDays": ["monday"], "label": "Gym", "sound": "birds", "snoozeEnabled": false, "isEnabled": true,
                "createdAt": "2026-12-23T10:00:00Z", "updatedAt": "2026-12-23T10:00:00Z"
            }]}
            """#.utf8
        )

        let alarms = try await withDependencies {
            $0[APIClient.self].send = { _ in response }
        } operation: {
            try await AlarmAPI.liveValue.list()
        }

        let id = try #require(UUID(uuidString: "C70ED2EB-5B03-4C4A-9A7F-ADCB5B90E425"))
        #expect(
            alarms == [
                Alarm(
                    id: id, hour: 7, minute: 30, repeatDays: [.monday], label: "Gym", sound: .birds,
                    snoozeEnabled: false
                ),
            ]
        )
    }
}
