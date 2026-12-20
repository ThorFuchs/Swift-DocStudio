@_spi(ResourceEvidence) import DocumentStyles
import Foundation

// Builds the output key of one document from synthetic resource identities
// and prints its evidence. Nothing here loads a font.

let theme = try ResolvedTheme(BuiltinThemes.all[0])
let roles: [DocumentStyleRole] = [.body, .code]
let requests = FontUseRequest.requests(for: theme, mode: .light, roles: roles)

// What a host adapter would report after checking the files.
let faces = requests.enumerated().map { index, request in
    FontFaceIdentity(
        origin: .catalog, familyID: request.familyName.lowercased().replacingOccurrences(of: " ", with: "-"),
        familyName: request.familyName, faceID: request.faceID,
        sha256: String(repeating: String(index + 1), count: 64))
}
let availability = FontAvailabilitySnapshot(catalogRevision: "example", faces: faces)

for purpose in [ResourceEvidencePurpose.preview, .strictExport] {
    let evidence = ResourceEvidence(
        theme: theme, mode: .light, profileVersion: "example-profile/1", rendererVersion: "example-renderer/1",
        requests: requests, availability: availability, purpose: purpose)
    print("purpose: \(purpose.rawValue)")
    print(evidence.canonicalText, terminator: "")
    print("key: \(evidence.key)")
    do {
        try evidence.requireStrictExport()
        print("strict export: allowed")
    } catch {
        print("strict export: refused \(error)")
    }
    print()
}
