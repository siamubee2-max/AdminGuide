import Foundation

/// A short, senior-friendly editorial guide shown in the Communauté section.
/// Content covers **French administration** (the app's primary audience) but is
/// written in the user's interface language.
struct EditorialArticle: Identifiable, Sendable {
    struct Block: Sendable {
        let heading: String
        let body: String
    }

    let id: String
    let symbol: String
    let title: String
    let summary: String
    let blocks: [Block]
}

/// Static editorial catalog. Kept in code (like `L10n`) so it ships offline,
/// works without a backend, and stays versioned with the app.
enum EditorialContent {
    static func articles(_ language: AppLanguage) -> [EditorialArticle] {
        catalog[language] ?? catalog[.fr]!
    }

    static func article(id: String, language: AppLanguage) -> EditorialArticle? {
        articles(language).first { $0.id == id }
    }

    // MARK: - Catalog

    private static let catalog: [AppLanguage: [EditorialArticle]] = [
        .fr: [
            EditorialArticle(
                id: "impots", symbol: "doc.text.magnifyingglass",
                title: "Comprendre votre avis d'imposition",
                summary: "Les éléments à vérifier en premier, sans jargon.",
                blocks: [
                    .init(heading: "Ce qu'il faut regarder d'abord",
                          body: "Trois informations comptent : le montant à payer (ou à recevoir), la date limite, et le mode de paiement attendu. Elles figurent dans le cadre en haut de la première page de l'avis."),
                    .init(heading: "Vérifiez le revenu retenu",
                          body: "Comparez le « revenu fiscal de référence » avec vos revenus réels (pension, salaires). Une erreur peut être corrigée, même après la date limite : c'est un droit, et la démarche est gratuite."),
                    .init(heading: "Un montant inattendu ?",
                          body: "Un montant inhabituel vient souvent d'un changement de situation : départ en retraite, veuvage, revenu exceptionnel. En cas de doute, appelez le numéro indiqué sur l'avis ou rendez-vous dans votre centre des finances publiques."),
                    .init(heading: "Le bon réflexe",
                          body: "Scannez l'avis dans AdminGuide : l'application vous indique l'urgence, la date limite et l'action à faire, en mots simples."),
                ]
            ),
            EditorialArticle(
                id: "energie", symbol: "bolt.fill",
                title: "Facture d'énergie : réagir sans stress",
                summary: "Régularisation, relevé estimé, montant trop élevé : vos droits.",
                blocks: [
                    .init(heading: "La « régularisation », c'est quoi ?",
                          body: "Une fois par an, votre fournisseur compare votre consommation réelle à vos mensualités. Si vous avez consommé plus que prévu, un complément vous est demandé : c'est la facture de régularisation."),
                    .init(heading: "Vérifiez avant de payer",
                          body: "Regardez si le relevé de compteur est « réel » ou « estimé », la période facturée, et le prix au kWh. Une facture estimée peut être corrigée : transmettez votre vrai relevé à votre fournisseur."),
                    .init(heading: "Montant trop élevé ?",
                          body: "Vous pouvez demander un échéancier de paiement, que le fournisseur doit étudier. En cas de difficulté, le chèque énergie et le médiateur national de l'énergie existent pour vous aider — leurs démarches sont gratuites."),
                ]
            ),
            EditorialArticle(
                id: "arnaques", symbol: "exclamationmark.shield.fill",
                title: "Reconnaître un faux courrier",
                summary: "Les signes d'une arnaque, et quoi faire en cas de doute.",
                blocks: [
                    .init(heading: "Les signes qui doivent alerter",
                          body: "Un paiement « urgent » exigé par carte prépayée ou lien à scanner, des fautes d'orthographe, une adresse d'expéditeur étrange, des menaces comme « dernier avertissement avant poursuites » : méfiance."),
                    .init(heading: "L'administration ne fait jamais ça",
                          body: "Ni les impôts, ni la CAF, ni l'Assurance maladie ne demandent vos coordonnées bancaires par SMS ou courrier pour un « remboursement ». Le paiement des impôts passe par impots.gouv.fr, jamais par un lien reçu par message."),
                    .init(heading: "En cas de doute",
                          body: "Ne payez rien et ne rappelez pas le numéro du courrier. Contactez l'organisme par son numéro officiel, montrez la lettre à un proche, ou scannez-la dans AdminGuide pour une première analyse."),
                    .init(heading: "Si vous avez été victime",
                          body: "Prévenez immédiatement votre banque pour faire opposition, signalez les faits sur signal.conso.gouv.fr, ou appelez Info Escroqueries au 0 805 805 817 (appel gratuit)."),
                ]
            ),
            EditorialArticle(
                id: "conservation", symbol: "archivebox.fill",
                title: "Combien de temps garder vos papiers ?",
                summary: "Ce qui se garde à vie, et ce qui peut être jeté.",
                blocks: [
                    .init(heading: "À garder à vie",
                          body: "Livret de famille, actes d'état civil, diplômes, bulletins de salaire, contrats de travail et relevés de carrière (précieux pour la retraite), titres de propriété."),
                    .init(heading: "À garder quelques années",
                          body: "Avis d'imposition : 3 ans. Factures d'électricité et de gaz : 5 ans. Relevés bancaires : 5 ans. Quittances de loyer : 3 ans après la fin de la location. Contrats d'assurance : 2 ans après résiliation."),
                    .init(heading: "Le réflexe numérique",
                          body: "Un courrier scanné dans AdminGuide reste archivé, classé et facile à retrouver. Conservez tout de même les originaux les plus importants : état civil, propriété, carrière."),
                ]
            ),
        ],

        .en: [
            EditorialArticle(
                id: "impots", symbol: "doc.text.magnifyingglass",
                title: "Understanding your French tax notice",
                summary: "What to check first, in plain words.",
                blocks: [
                    .init(heading: "Look at these three things first",
                          body: "Three details matter: the amount to pay (or receive), the deadline, and the expected payment method. All three appear in the box at the top of the notice's first page."),
                    .init(heading: "Check the income on record",
                          body: "Compare the « revenu fiscal de référence » with your actual income (pension, salary). Mistakes can be corrected even after the filing deadline — it is your right, and the process is free."),
                    .init(heading: "An unexpected amount?",
                          body: "An unusual amount often comes from a change in situation: retirement, widowhood, exceptional income. When in doubt, call the number printed on the notice or visit your local tax office (centre des finances publiques)."),
                    .init(heading: "The right reflex",
                          body: "Scan the notice in AdminGuide: the app tells you the urgency, the deadline and the action to take, in plain words."),
                ]
            ),
            EditorialArticle(
                id: "energie", symbol: "bolt.fill",
                title: "Energy bills: respond without stress",
                summary: "Adjustment bills, estimated readings, high amounts: your rights.",
                blocks: [
                    .init(heading: "What is an adjustment bill?",
                          body: "Once a year, your provider compares your actual consumption with your monthly payments. If you used more than expected, you are asked for the difference: that is the adjustment bill (« régularisation »)."),
                    .init(heading: "Check before you pay",
                          body: "See whether the meter reading is « réel » (actual) or « estimé » (estimated), the billing period, and the price per kWh. An estimated bill can be corrected: send your real meter reading to your provider."),
                    .init(heading: "Amount too high?",
                          body: "You can request a payment plan, which the provider must consider. If you are struggling, the « chèque énergie » and the national energy ombudsman (médiateur national de l'énergie) can help — both are free."),
                ]
            ),
            EditorialArticle(
                id: "arnaques", symbol: "exclamationmark.shield.fill",
                title: "Spotting a fake letter",
                summary: "The warning signs of a scam, and what to do.",
                blocks: [
                    .init(heading: "Warning signs",
                          body: "An « urgent » payment demanded by prepaid card or a link to scan, spelling mistakes, a strange sender address, threats like « final warning before legal action »: be suspicious."),
                    .init(heading: "The administration never does this",
                          body: "Neither the tax office, nor CAF, nor the health insurance (Assurance maladie) ask for your bank details by SMS or letter for a « refund ». Tax payments go through impots.gouv.fr, never through a link received by message."),
                    .init(heading: "When in doubt",
                          body: "Pay nothing and do not call the number in the letter. Contact the organisation through its official number, show the letter to someone you trust, or scan it in AdminGuide for a first analysis."),
                    .init(heading: "If you were a victim",
                          body: "Tell your bank immediately to block payments, report it on signal.conso.gouv.fr, or call Info Escroqueries on 0 805 805 817 (free call)."),
                ]
            ),
            EditorialArticle(
                id: "conservation", symbol: "archivebox.fill",
                title: "How long to keep your papers?",
                summary: "What to keep for life, and what can be thrown away.",
                blocks: [
                    .init(heading: "Keep for life",
                          body: "Family record book (livret de famille), civil status documents, diplomas, payslips, work contracts and career statements (precious for your pension), property deeds."),
                    .init(heading: "Keep for a few years",
                          body: "Tax notices: 3 years. Electricity and gas bills: 5 years. Bank statements: 5 years. Rent receipts: 3 years after the end of the lease. Insurance contracts: 2 years after cancellation."),
                    .init(heading: "The digital reflex",
                          body: "A letter scanned in AdminGuide stays archived, sorted and easy to find. Still keep the most important originals: civil status, property, career."),
                ]
            ),
        ],

        .es: [
            EditorialArticle(
                id: "impots", symbol: "doc.text.magnifyingglass",
                title: "Entender su aviso de impuestos francés",
                summary: "Qué comprobar primero, en palabras sencillas.",
                blocks: [
                    .init(heading: "Mire primero estos tres datos",
                          body: "Tres datos importan: el importe a pagar (o a recibir), la fecha límite y el modo de pago esperado. Los tres figuran en el recuadro superior de la primera página del aviso."),
                    .init(heading: "Compruebe los ingresos registrados",
                          body: "Compare el « revenu fiscal de référence » con sus ingresos reales (pensión, salario). Un error puede corregirse incluso después del plazo: es su derecho y el trámite es gratuito."),
                    .init(heading: "¿Un importe inesperado?",
                          body: "Un importe inusual suele deberse a un cambio de situación: jubilación, viudedad, ingreso excepcional. En caso de duda, llame al número indicado en el aviso o acuda a su oficina de hacienda (centre des finances publiques)."),
                    .init(heading: "El buen reflejo",
                          body: "Escanee el aviso en AdminGuide: la aplicación le indica la urgencia, la fecha límite y la acción a realizar, con palabras sencillas."),
                ]
            ),
            EditorialArticle(
                id: "energie", symbol: "bolt.fill",
                title: "Facturas de energía: responder sin estrés",
                summary: "Regularización, lectura estimada, importe elevado: sus derechos.",
                blocks: [
                    .init(heading: "¿Qué es la « régularisation »?",
                          body: "Una vez al año, su proveedor compara su consumo real con sus mensualidades. Si consumió más de lo previsto, se le pide la diferencia: es la factura de regularización."),
                    .init(heading: "Compruebe antes de pagar",
                          body: "Mire si la lectura del contador es « réel » (real) o « estimé » (estimada), el periodo facturado y el precio por kWh. Una factura estimada puede corregirse: envíe su lectura real al proveedor."),
                    .init(heading: "¿Importe demasiado alto?",
                          body: "Puede pedir un plan de pagos, que el proveedor debe estudiar. Si tiene dificultades, el « chèque énergie » y el mediador nacional de la energía pueden ayudarle — ambos trámites son gratuitos."),
                ]
            ),
            EditorialArticle(
                id: "arnaques", symbol: "exclamationmark.shield.fill",
                title: "Reconocer una carta falsa",
                summary: "Las señales de una estafa y qué hacer en caso de duda.",
                blocks: [
                    .init(heading: "Señales de alerta",
                          body: "Un pago « urgente » exigido con tarjeta prepago o un enlace para escanear, faltas de ortografía, un remitente extraño, amenazas como « último aviso antes de acciones legales »: desconfíe."),
                    .init(heading: "La administración nunca hace esto",
                          body: "Ni hacienda, ni la CAF, ni el seguro de salud (Assurance maladie) piden sus datos bancarios por SMS o carta para un « reembolso ». El pago de impuestos se hace en impots.gouv.fr, nunca por un enlace recibido por mensaje."),
                    .init(heading: "En caso de duda",
                          body: "No pague nada y no llame al número de la carta. Contacte con el organismo por su número oficial, muestre la carta a alguien de confianza o escanéela en AdminGuide para un primer análisis."),
                    .init(heading: "Si ha sido víctima",
                          body: "Avise de inmediato a su banco para bloquear pagos, denuncie en signal.conso.gouv.fr o llame a Info Escroqueries al 0 805 805 817 (llamada gratuita)."),
                ]
            ),
            EditorialArticle(
                id: "conservation", symbol: "archivebox.fill",
                title: "¿Cuánto tiempo guardar sus papeles?",
                summary: "Qué guardar de por vida y qué puede tirarse.",
                blocks: [
                    .init(heading: "Guardar de por vida",
                          body: "Libro de familia (livret de famille), actas de estado civil, diplomas, nóminas, contratos de trabajo y certificados de carrera (valiosos para la jubilación), títulos de propiedad."),
                    .init(heading: "Guardar algunos años",
                          body: "Avisos de impuestos: 3 años. Facturas de luz y gas: 5 años. Extractos bancarios: 5 años. Recibos de alquiler: 3 años tras el fin del contrato. Contratos de seguro: 2 años tras la cancelación."),
                    .init(heading: "El reflejo digital",
                          body: "Una carta escaneada en AdminGuide queda archivada, clasificada y fácil de encontrar. Conserve igualmente los originales más importantes: estado civil, propiedad, carrera."),
                ]
            ),
        ],

        .de: [
            EditorialArticle(
                id: "impots", symbol: "doc.text.magnifyingglass",
                title: "Ihren französischen Steuerbescheid verstehen",
                summary: "Was Sie zuerst prüfen sollten, in einfachen Worten.",
                blocks: [
                    .init(heading: "Diese drei Angaben zuerst",
                          body: "Drei Angaben zählen: der zu zahlende (oder zu erhaltende) Betrag, die Frist und die erwartete Zahlungsweise. Alle drei stehen im Kasten oben auf der ersten Seite des Bescheids."),
                    .init(heading: "Prüfen Sie das erfasste Einkommen",
                          body: "Vergleichen Sie das « revenu fiscal de référence » mit Ihren tatsächlichen Einkünften (Rente, Gehalt). Ein Fehler kann auch nach der Frist korrigiert werden — das ist Ihr Recht, und es ist kostenlos."),
                    .init(heading: "Ein unerwarteter Betrag?",
                          body: "Ein ungewöhnlicher Betrag hat oft eine Ursache: Renteneintritt, Verwitwung, einmalige Einkünfte. Im Zweifel rufen Sie die Nummer auf dem Bescheid an oder besuchen Sie Ihr Finanzamt (centre des finances publiques)."),
                    .init(heading: "Der richtige Reflex",
                          body: "Scannen Sie den Bescheid in AdminGuide: Die App zeigt Ihnen Dringlichkeit, Frist und die nötige Aktion — in einfachen Worten."),
                ]
            ),
            EditorialArticle(
                id: "energie", symbol: "bolt.fill",
                title: "Energierechnung: ohne Stress reagieren",
                summary: "Nachzahlung, geschätzter Zählerstand, hoher Betrag: Ihre Rechte.",
                blocks: [
                    .init(heading: "Was ist die « régularisation »?",
                          body: "Einmal im Jahr vergleicht Ihr Anbieter Ihren tatsächlichen Verbrauch mit Ihren Monatszahlungen. Haben Sie mehr verbraucht, wird die Differenz nachgefordert: die Nachzahlungsrechnung."),
                    .init(heading: "Vor dem Zahlen prüfen",
                          body: "Prüfen Sie, ob der Zählerstand « réel » (abgelesen) oder « estimé » (geschätzt) ist, den Abrechnungszeitraum und den kWh-Preis. Eine geschätzte Rechnung kann korrigiert werden: Übermitteln Sie Ihren echten Zählerstand."),
                    .init(heading: "Betrag zu hoch?",
                          body: "Sie können eine Ratenzahlung beantragen, die der Anbieter prüfen muss. Bei Schwierigkeiten helfen der « chèque énergie » und der nationale Energie-Ombudsmann (médiateur national de l'énergie) — kostenlos."),
                ]
            ),
            EditorialArticle(
                id: "arnaques", symbol: "exclamationmark.shield.fill",
                title: "Einen gefälschten Brief erkennen",
                summary: "Die Warnzeichen eines Betrugs — und was im Zweifel zu tun ist.",
                blocks: [
                    .init(heading: "Warnzeichen",
                          body: "Eine « dringende » Zahlung per Prepaid-Karte oder Scan-Link, Rechtschreibfehler, eine seltsame Absenderadresse, Drohungen wie « letzte Mahnung vor rechtlichen Schritten »: Vorsicht."),
                    .init(heading: "Das macht die Verwaltung nie",
                          body: "Weder das Finanzamt noch die CAF noch die Krankenversicherung (Assurance maladie) fragen per SMS oder Brief nach Ihren Bankdaten für eine « Erstattung ». Steuern zahlt man über impots.gouv.fr, nie über einen zugesandten Link."),
                    .init(heading: "Im Zweifel",
                          body: "Zahlen Sie nichts und rufen Sie nicht die Nummer aus dem Brief an. Kontaktieren Sie die Behörde über ihre offizielle Nummer, zeigen Sie den Brief einer Vertrauensperson oder scannen Sie ihn in AdminGuide."),
                    .init(heading: "Wenn Sie Opfer wurden",
                          body: "Informieren Sie sofort Ihre Bank, um Zahlungen zu sperren, melden Sie den Fall auf signal.conso.gouv.fr oder rufen Sie Info Escroqueries an: 0 805 805 817 (gebührenfrei)."),
                ]
            ),
            EditorialArticle(
                id: "conservation", symbol: "archivebox.fill",
                title: "Wie lange Unterlagen aufbewahren?",
                summary: "Was lebenslang bleibt und was weg kann.",
                blocks: [
                    .init(heading: "Lebenslang aufbewahren",
                          body: "Familienbuch (livret de famille), Personenstandsurkunden, Zeugnisse, Gehaltsabrechnungen, Arbeitsverträge und Rentenverläufe (wichtig für die Rente), Eigentumsurkunden."),
                    .init(heading: "Einige Jahre aufbewahren",
                          body: "Steuerbescheide: 3 Jahre. Strom- und Gasrechnungen: 5 Jahre. Kontoauszüge: 5 Jahre. Mietquittungen: 3 Jahre nach Mietende. Versicherungsverträge: 2 Jahre nach Kündigung."),
                    .init(heading: "Der digitale Reflex",
                          body: "Ein in AdminGuide gescannter Brief bleibt archiviert, sortiert und leicht auffindbar. Bewahren Sie die wichtigsten Originale trotzdem auf: Personenstand, Eigentum, Berufsleben."),
                ]
            ),
        ],

        .it: [
            EditorialArticle(
                id: "impots", symbol: "doc.text.magnifyingglass",
                title: "Capire l'avviso d'imposta francese",
                summary: "Cosa controllare per primo, con parole semplici.",
                blocks: [
                    .init(heading: "Guarda prima questi tre dati",
                          body: "Contano tre informazioni: l'importo da pagare (o da ricevere), la scadenza e la modalità di pagamento richiesta. Le trovi nel riquadro in alto nella prima pagina dell'avviso."),
                    .init(heading: "Controlla il reddito registrato",
                          body: "Confronta il « revenu fiscal de référence » con i tuoi redditi reali (pensione, stipendio). Un errore può essere corretto anche dopo la scadenza: è un tuo diritto e la procedura è gratuita."),
                    .init(heading: "Un importo inatteso?",
                          body: "Un importo insolito deriva spesso da un cambiamento: pensionamento, vedovanza, reddito eccezionale. In caso di dubbio, chiama il numero indicato sull'avviso o recati al tuo ufficio delle imposte (centre des finances publiques)."),
                    .init(heading: "Il riflesso giusto",
                          body: "Scansiona l'avviso in AdminGuide: l'app ti indica l'urgenza, la scadenza e l'azione da fare, con parole semplici."),
                ]
            ),
            EditorialArticle(
                id: "energie", symbol: "bolt.fill",
                title: "Bolletta dell'energia: reagire senza stress",
                summary: "Conguaglio, lettura stimata, importo alto: i tuoi diritti.",
                blocks: [
                    .init(heading: "Cos'è la « régularisation »?",
                          body: "Una volta all'anno il fornitore confronta il consumo reale con le tue rate mensili. Se hai consumato più del previsto, ti viene chiesta la differenza: è la bolletta di conguaglio."),
                    .init(heading: "Controlla prima di pagare",
                          body: "Verifica se la lettura del contatore è « réel » (reale) o « estimé » (stimata), il periodo fatturato e il prezzo al kWh. Una bolletta stimata può essere corretta: invia la lettura reale al fornitore."),
                    .init(heading: "Importo troppo alto?",
                          body: "Puoi chiedere una rateizzazione, che il fornitore deve valutare. In caso di difficoltà, il « chèque énergie » e il mediatore nazionale dell'energia possono aiutarti — gratuitamente."),
                ]
            ),
            EditorialArticle(
                id: "arnaques", symbol: "exclamationmark.shield.fill",
                title: "Riconoscere una lettera falsa",
                summary: "I segnali di una truffa e cosa fare nel dubbio.",
                blocks: [
                    .init(heading: "I segnali d'allarme",
                          body: "Un pagamento « urgente » richiesto con carta prepagata o un link da scansionare, errori di ortografia, un mittente strano, minacce come « ultimo avviso prima di azioni legali »: diffida."),
                    .init(heading: "L'amministrazione non lo fa mai",
                          body: "Né il fisco, né la CAF, né l'assicurazione sanitaria (Assurance maladie) chiedono le tue coordinate bancarie via SMS o lettera per un « rimborso ». Le imposte si pagano su impots.gouv.fr, mai tramite un link ricevuto per messaggio."),
                    .init(heading: "Nel dubbio",
                          body: "Non pagare nulla e non richiamare il numero della lettera. Contatta l'ente al suo numero ufficiale, mostra la lettera a una persona di fiducia o scansionala in AdminGuide per una prima analisi."),
                    .init(heading: "Se sei stato vittima",
                          body: "Avvisa subito la tua banca per bloccare i pagamenti, segnala su signal.conso.gouv.fr o chiama Info Escroqueries allo 0 805 805 817 (chiamata gratuita)."),
                ]
            ),
            EditorialArticle(
                id: "conservation", symbol: "archivebox.fill",
                title: "Per quanto tempo conservare i documenti?",
                summary: "Cosa tenere per sempre e cosa si può buttare.",
                blocks: [
                    .init(heading: "Da conservare per sempre",
                          body: "Libretto di famiglia (livret de famille), atti di stato civile, diplomi, buste paga, contratti di lavoro ed estratti contributivi (preziosi per la pensione), atti di proprietà."),
                    .init(heading: "Da conservare qualche anno",
                          body: "Avvisi d'imposta: 3 anni. Bollette di luce e gas: 5 anni. Estratti conto: 5 anni. Ricevute d'affitto: 3 anni dopo la fine della locazione. Contratti assicurativi: 2 anni dopo la disdetta."),
                    .init(heading: "Il riflesso digitale",
                          body: "Una lettera scansionata in AdminGuide resta archiviata, ordinata e facile da ritrovare. Conserva comunque gli originali più importanti: stato civile, proprietà, carriera."),
                ]
            ),
        ],

        .pt: [
            EditorialArticle(
                id: "impots", symbol: "doc.text.magnifyingglass",
                title: "Compreender o aviso de impostos francês",
                summary: "O que verificar primeiro, em palavras simples.",
                blocks: [
                    .init(heading: "Veja primeiro estes três dados",
                          body: "Três informações contam: o montante a pagar (ou a receber), o prazo e o modo de pagamento esperado. Encontram-se no quadro no topo da primeira página do aviso."),
                    .init(heading: "Verifique o rendimento registado",
                          body: "Compare o « revenu fiscal de référence » com os seus rendimentos reais (pensão, salário). Um erro pode ser corrigido mesmo após o prazo: é um direito seu e o processo é gratuito."),
                    .init(heading: "Um montante inesperado?",
                          body: "Um montante invulgar resulta muitas vezes de uma mudança de situação: reforma, viuvez, rendimento excecional. Em caso de dúvida, ligue para o número indicado no aviso ou dirija-se à sua repartição de finanças (centre des finances publiques)."),
                    .init(heading: "O bom reflexo",
                          body: "Digitalize o aviso no AdminGuide: a aplicação indica-lhe a urgência, o prazo e a ação a tomar, em palavras simples."),
                ]
            ),
            EditorialArticle(
                id: "energie", symbol: "bolt.fill",
                title: "Fatura de energia: reagir sem stress",
                summary: "Regularização, leitura estimada, montante elevado: os seus direitos.",
                blocks: [
                    .init(heading: "O que é a « régularisation »?",
                          body: "Uma vez por ano, o fornecedor compara o seu consumo real com as suas mensalidades. Se consumiu mais do que o previsto, é-lhe pedida a diferença: é a fatura de regularização."),
                    .init(heading: "Verifique antes de pagar",
                          body: "Veja se a leitura do contador é « réel » (real) ou « estimé » (estimada), o período faturado e o preço por kWh. Uma fatura estimada pode ser corrigida: envie a sua leitura real ao fornecedor."),
                    .init(heading: "Montante demasiado alto?",
                          body: "Pode pedir um plano de pagamento, que o fornecedor deve analisar. Em caso de dificuldade, o « chèque énergie » e o mediador nacional da energia podem ajudar — gratuitamente."),
                ]
            ),
            EditorialArticle(
                id: "arnaques", symbol: "exclamationmark.shield.fill",
                title: "Reconhecer uma carta falsa",
                summary: "Os sinais de uma burla e o que fazer em caso de dúvida.",
                blocks: [
                    .init(heading: "Sinais de alerta",
                          body: "Um pagamento « urgente » exigido por cartão pré-pago ou um link para digitalizar, erros ortográficos, um remetente estranho, ameaças como « último aviso antes de ação judicial »: desconfie."),
                    .init(heading: "A administração nunca faz isto",
                          body: "Nem as finanças, nem a CAF, nem o seguro de saúde (Assurance maladie) pedem os seus dados bancários por SMS ou carta para um « reembolso ». Os impostos pagam-se em impots.gouv.fr, nunca através de um link recebido por mensagem."),
                    .init(heading: "Em caso de dúvida",
                          body: "Não pague nada e não ligue para o número da carta. Contacte o organismo pelo número oficial, mostre a carta a alguém de confiança ou digitalize-a no AdminGuide para uma primeira análise."),
                    .init(heading: "Se foi vítima",
                          body: "Avise imediatamente o seu banco para bloquear pagamentos, denuncie em signal.conso.gouv.fr ou ligue para o Info Escroqueries: 0 805 805 817 (chamada gratuita)."),
                ]
            ),
            EditorialArticle(
                id: "conservation", symbol: "archivebox.fill",
                title: "Quanto tempo guardar os seus papéis?",
                summary: "O que guardar para toda a vida e o que pode deitar fora.",
                blocks: [
                    .init(heading: "Guardar para toda a vida",
                          body: "Livro de família (livret de famille), certidões de estado civil, diplomas, recibos de vencimento, contratos de trabalho e registos de carreira (preciosos para a reforma), títulos de propriedade."),
                    .init(heading: "Guardar alguns anos",
                          body: "Avisos de impostos: 3 anos. Faturas de eletricidade e gás: 5 anos. Extratos bancários: 5 anos. Recibos de renda: 3 anos após o fim do arrendamento. Contratos de seguro: 2 anos após a rescisão."),
                    .init(heading: "O reflexo digital",
                          body: "Uma carta digitalizada no AdminGuide fica arquivada, organizada e fácil de encontrar. Guarde na mesma os originais mais importantes: estado civil, propriedade, carreira."),
                ]
            ),
        ],
    ]
}
