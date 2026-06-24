import SwiftUI

struct FamilyView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var prenom = ""
    @State private var showAdd = false

    var body: some View {
        List {
            Section("Membres") {
                ForEach(environment.family.members) { member in
                    HStack {
                        Image(systemName: member.avatarSymbol)
                            .foregroundStyle(InkTheme.Colors.accent)
                        VStack(alignment: .leading) {
                            Text(member.prenom).font(.headline)
                            Text(member.role.label).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { indexSet in
                    for i in indexSet {
                        environment.family.remove(id: environment.family.members[i].id)
                    }
                }
            }
            Section {
                Button("Ajouter un membre") { showAdd = true }
            }
        }
        .navigationTitle(L10n.t("family.title", language: environment.settings.language))
        .refreshable { await environment.family.load() }
        .alert("Nouveau membre", isPresented: $showAdd) {
            TextField("Prénom", text: $prenom)
            Button("Ajouter") {
                environment.family.add(FamilyMember(prenom: prenom, role: .viewer))
                prenom = ""
            }
            Button("Annuler", role: .cancel) {}
        }
    }
}
