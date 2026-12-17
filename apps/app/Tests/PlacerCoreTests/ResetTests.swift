import Foundation
import Testing
import PlacerCore

@Test func `a reset leaves only the defaults, the menu bar spot and the login record`() throws {
  let domain = "me.arianpradana.windowplacer.reset-test"
  let defaults = try #require(UserDefaults(suiteName: domain))
  defer { defaults.removePersistentDomain(forName: domain) }
  defaults.setPersistentDomain([
    "cycles": false, "dragSnap": true, "hotkey.leftHalf": Data(),
    "NSWindow Frame Settings": "10 10 600 400", "NSStatusItem Visible windowplacer": false,
    "NSStatusItem Preferred Position windowplacer": 330.0, "loginItemConfigured": true,
  ], forName: domain)

  ResetToDefaults.run(defaults, domain: domain)

  let left = try #require(defaults.persistentDomain(forName: domain))
  #expect(left.keys.sorted() == ["NSStatusItem Preferred Position windowplacer", "loginItemConfigured"])
  #expect(defaults.double(forKey: "NSStatusItem Preferred Position windowplacer") == 330)
  #expect(defaults.object(forKey: "cycles") == nil)
  #expect(defaults.object(forKey: "hotkey.leftHalf") == nil)
}
