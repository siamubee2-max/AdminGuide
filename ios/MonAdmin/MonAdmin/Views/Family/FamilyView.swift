import SwiftUI

struct FamilyView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var prenom = ""
    @State private var showAdd = false

    var body: some View {
        List {
            Section(L10n.t("family.members_section", language: environment.settings.language)) {
                ForEach(environment.family.members) { member in
                    HStack {
                        Image(systemName: member.avatarSymbol)
                            .foregroundStyle(InkTheme.Colors.accent)
                        VStack(alignment: .leading) {
                            Text(member.prenom).font(.headline)
                            Text(member.role.localizedLabel(environment.settings.language)).font(.caption).foregroundStyle(.secondary)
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
                Button(L10n.t("family.add_member", language: environment.settings.language)) { showAdd = true }
            }
        }
        .navigationTitle(L10n.t("family.title", language: environment.settings.language))
        .refreshable { await environment.family.load() }
        .alert(L10n.t("family.new_member", language: environment.settings.language), isPresented: $showAdd) {
            TextField(L10n.t("common.firstname", language: environment.settings.language), text: $prenom)
            Button(L10n.t("common.add", language: environment.settings.language)) {
                environment.family.add(FamilyMember(prenom: prenom, role: .viewer))
                prenom = ""
            }
            Button(L10n.t("common.cancel", language: environment.settings.language), role: .cancel) {}
        }
    }
}
