"""Listes de la brochure indexées comme passages complets.

L'extraction de texte ne lit pas les logos et le chunking peut couper une
liste. Chaque liste devient donc un passage autonome, avec son vrai numéro
de page. Les listes ci-dessous sont transcrites depuis le PDF et ses images.
"""

import re
import unicodedata

# Page 25 : 37 logos, dans l'ordre d'affichage.
PARTNER_COMPANIES = [
    "Attijariwafa bank", "Atos", "Alten", "AXA", "Autoroutes du Maroc",
    "Bank of Africa", "Banque Populaire", "BCG", "Bosch",
    "Capgemini Engineering", "CGI", "CIH Bank", "Cooper Pharma", "Cosumar",
    "Deloitte Nearshore", "DXC Technology", "Ericsson", "Forvia", "Hilti",
    "Hirschmann Automotive", "LafargeHolcim", "Leoni", "Nestlé", "OCP",
    "Orange Business Services", "RMA (Royale Marocaine d'Assurance)",
    "Saham Bank", "Siemens", "Safran", "Sanlam", "Schneider Electric",
    "TGCC", "Sofrecom", "Sopra Banking Software", "Vinci Energies",
    "Wafa Assurance", "Yazaki",
]

# Page 6 : logos placés autour de la carte d'Afrique.
HONORIS_MEMBERS = [
    "EMSI", "Le Wagon (institution partenaire)", "Université Mundiapolis",
    "EAC (École d'Architecture et de Paysage de Casablanca)",
    "Université Centrale", "Esprit",
    "UPSAT (Faculté des Sciences de la Santé, Sousse, Tunis, Sfax)",
    "IMSET", "Académie d'Art de Carthage", "Nile University of Nigeria",
    "Honoris Educational Network", "Regent Business School",
    "Red & Yellow Creative School of Business", "FEDISA Fashion School",
    "MANCOSA", "The Animation School",
]

# Page 35.
ACADEMIC_PARTNERS = [
    "ENSTA Bretagne (France)",
    "CentraleSupélec (France)",
    "3IL École d'Ingénieurs en Informatique (France)",
    "2iL Institut en Innovation Logistique (France)",
    "Université Côte d'Azur (France)",
    "Université de Lorraine (France)",
    "ESPRIT École Supérieure Privée d'Ingénieurs de Tunis (Tunisie)",
]

PASSAGES = [
    (25, "Entreprises partenaires de l'EMSI (nos partenaires nous font "
         "confiance). L'EMSI a plus de 260 entreprises partenaires qui "
         "recrutent, forment et accompagnent ses élèves. Entreprises citées "
         f"dans la brochure ({len(PARTNER_COMPANIES)}) :\n- "
         + "\n- ".join(PARTNER_COMPANIES)),
    (6, "Écoles et universités du réseau Honoris United Universities, dont "
        "l'EMSI est membre :\n- " + "\n- ".join(HONORIS_MEMBERS)),
    (6, "Chiffres clés du réseau Honoris United Universities : "
        "16 institutions ; plus de 76 campus ; plus de 100 000 étudiants de "
        "60 nationalités ; 1 Fab Lab accrédité par le MIT et 11 centres "
        "d'innovation ; plus de 200 000 lauréats ; plus de 490 programmes ; "
        "26 villes dans 10 pays ; plus de 250 partenariats avec des "
        "universités en Europe et aux États-Unis ; 26 centres de carrière."),
    (35, "Universités et écoles partenaires de l'EMSI à l'international "
         "(partenaires académiques) :\n- " + "\n- ".join(ACADEMIC_PARTNERS)),
    (39, "Campus de l'EMSI à Casablanca (7) :\n- Casablanca Maarif\n- "
         "Casablanca Centre 1\n- Casablanca Centre 2\n- Casablanca Les "
         "Orangers\n- Casablanca Roudani\n- Casablanca Moulay Youssef\n- "
         "Casa Anfa"),
    (39, "Campus de l'EMSI à Rabat (7) :\n- Rabat Agdal 1\n- Rabat Agdal 2"
         "\n- Rabat Souissi\n- Rabat Centre 1\n- Rabat Centre 2\n- Rabat "
         "Bouregreg\n- Rabat Hassan"),
    (39, "Campus de l'EMSI à Marrakech (2) :\n- Marrakech Centre\n- "
         "Marrakech Gueliz"),
    (2, "Villes où se trouvent les campus de l'EMSI (19 campus) :\n- "
        "Casablanca\n- Rabat\n- Marrakech\n- Tanger\n- Fès"),
    (32, "Laboratoires de recherche de l'EMSI :\n- LPRI (Casablanca)\n- LSIA "
         "(Tanger)\n- LAMIGEP (Marrakech)\n- SmartiLab (Rabat)"),
    (9, "Options (spécialisations) de la filière Génie Financier (GF) :\n- "
        "Actuariat et Finance\n- Ingénierie et Corporate Finance"),
    (9, "Options (spécialisations) de la filière Ingénierie Informatique et "
        "Réseaux (IIR) :\n- Intelligence Artificielle et Sciences des "
        "Données\n- Cybersécurité et Infrastructure Réseaux\n- "
        "Développement Digital et Systèmes d'Information"),
    # Faits isolés : un chiffre par passage, pour éviter les confusions.
    (4, "Nombre d'étudiants : l'EMSI a plus de 16 000 élèves ingénieurs en "
        "formation."),
    (4, "Nombre de lauréats (anciens étudiants) : l'EMSI a plus de 21 000 "
        "lauréats, dont plus de 5 000 actifs à l'international."),
    (4, "Nombre de laboratoires : l'EMSI a plus de 150 laboratoires de "
        "travaux pratiques."),
    (4, "Nombre de professeurs : l'EMSI a plus de 800 professeurs hautement "
        "qualifiés."),
    (28, "Taux d'emploi : près de 9 lauréats de l'EMSI sur 10 sont embauchés "
         "dans les 6 mois."),
    (28, "L'EMSI a 6 centres de carrières et plus de 400 recruteurs "
         "partenaires."),
    (9, "Durée de la formation d'ingénieur à l'EMSI : 5 ans, soit 2 années "
        "préparatoires puis 3 années de cycle d'ingénieur."),
    (5, "Directeur Général de l'EMSI : Mohammed El Rhabi."),
    (5, "Honoris United Universities est le premier réseau panafricain "
        "d'enseignement supérieur privé. L'EMSI en est membre depuis "
        "janvier 2018."),
    (4, "Ouverture de l'EMSI Rabat : 1996."),
    (4, "Ouverture de l'EMSI Marrakech : 2004."),
    (5, "Ouverture de l'EMSI Tanger : 2019."),
    (5, "Ouverture de l'EMSI Fès : 2023."),
    (5, "CDIO : l'EMSI a adhéré au réseau CDIO en 2024."),
    (23, "Pearson Vue : l'EMSI est un centre d'examen agréé Pearson Vue. Les "
         "étudiants peuvent passer les certifications au sein de leur "
         "établissement."),
    (28, "EMSI Community est une plateforme digitale qui favorise la "
         "rencontre entre les élèves ingénieurs, le réseau des lauréats, les "
         "entreprises et le corps professoral. Elle propose un programme de "
         "mentorat et des offres d'emploi (www.emsicommunity.com)."),
    (5, "Historique de l'EMSI de 2016 à 2025 : 2016, démarrage de la filière "
        "Génie Financier ; janvier 2018, l'EMSI rejoint le réseau Honoris "
        "United Universities ; mars 2018, l'EMSI est reconnue par l'État ; "
        "2019, ouverture de l'EMSI Tanger ; 2023, ouverture de l'EMSI Fès ; "
        "2024, adhésion au réseau CDIO et démarrage de la filière Génie "
        "Électrique et Systèmes Intelligents ; 2025, ouverture du nouveau "
        "campus à Casa Anfa."),
]

# Page des débouchés de chaque filière.
CAREER_PAGES = {
    11: "Ingénierie Informatique et Réseaux (IIR)",
    13: "Ingénierie des Automatismes et Informatique Industrielle (IAII)",
    15: "Génie Industriel (GI)",
    17: "Génie Électrique et Systèmes Intelligents (GESI)",
    19: "Génie Civil, Bâtiments et Travaux Publics (GC)",
    21: "Génie Financier (GF)",
}


def career_passages(text, page_number):
    """Un passage par domaine de débouchés, lu dans le texte de la page."""
    program = CAREER_PAGES.get(page_number)
    if program is None:
        return []

    groups = []
    inside = False
    for line in text.split("\n"):
        if line.startswith("DÉBOUCHÉS"):
            inside = True
        elif inside and line.startswith("• "):
            if groups:
                groups[-1][1].append(line[2:])
        elif inside:
            if line.startswith(("STRUCTURE", "CANDIDATEZ", "La formation")):
                break
            groups.append((line, []))
    all_jobs = [job for _, jobs in groups for job in jobs]
    return [
        f"Tous les débouchés et métiers de la filière {program} :\n- "
        + "\n- ".join(all_jobs)
    ] + [
        f"Débouchés professionnels de la filière {program}. Métiers après "
        f"une spécialisation en {domain} :\n- " + "\n- ".join(jobs)
        for domain, jobs in groups if jobs
    ]


CONTACT_PREFIX = "Adresse, téléphone et email du campus EMSI de "


CITY_PREFIX = "Coordonnées (adresses, téléphones) de tous les campus EMSI de "


def contact_passages(text, page_number):
    """Un passage par campus, puis un par ville à plusieurs campus (page 39)."""
    if page_number != 39:
        return []

    contacts = [
        # « RABAT RABAT AGDAL 1 » : le titre de la colonne précède le campus.
        re.sub(r"^(\w+) (?=\1\b)", "", line)
        for line in text.split("\n") if "Tél :" in line
    ]
    cities = {
        # « CASA ANFA » est un campus de Casablanca.
        city: [c for c in contacts if c.startswith(start)]
        for city, start in (
            ("Casablanca", "CASA"), ("Rabat", "RABAT"),
            ("Marrakech", "MARRAKECH"),
        )
    }
    return [CONTACT_PREFIX + contact for contact in contacts] + [
        f"{CITY_PREFIX}{city} :\n- " + "\n- ".join(items)
        for city, items in cities.items()
    ]


# Sujets à part entière : « et honoris ? » n'est pas une suite de question.
STANDALONE_TOPIC = re.compile(r"honoris|pearson|cdio|community", re.I)

LIST_QUESTION = re.compile(
    r"\b(quels|quelles|quel(le)? (sont|metiers?|ecoles?|entreprises?)|"
    r"listes?|lister|cite[rz]?|donne[rz]?|tou(s|tes) les|options)\b|^les\b"
)

# Fautes fréquentes, corrigées avant la recherche.
SPELLING = [
    (r"\bfes\b", "Fès"),
    (r"\bpearson\b(?! vue)", "Pearson Vue"),
    (r"\blemsi\b", "l'EMSI"),
    (r"\bd ?emsi\b", "d'EMSI"),
    (r"\bcest\b", "c'est"),
    (r"\bpartenair(s?)\b", r"partenaire\1"),
    (r"\buniversite(s?)\b", r"université\1"),
    (r"\becole(s?)\b", r"école\1"),
    (r"\bfiliere(s?)\b", r"filière\1"),
    (r"\bmetier(s?)\b", r"métier\1"),
    (r"\bgenie\b", "génie"),
]


def correct_spelling(question):
    for pattern, replacement in SPELLING:
        question = re.sub(pattern, replacement, question, flags=re.I)
    return question


def _normalize(text):
    """Minuscules, sans accents."""
    text = unicodedata.normalize("NFD", text.lower().replace("’", "'"))
    return "".join(c for c in text if unicodedata.category(c) != "Mn")


def _words(text):
    """Mots d'au moins 3 lettres, sans la marque du pluriel."""
    return {w.rstrip("s") for w in re.findall(r"\w{3,}", _normalize(text))}


def _similar_words(question, title):
    a, b = _words(question), _words(title)
    return len(a & b) / len(a | b)


CONTACT_QUESTION = re.compile(
    r"\badresses?\b|\btel\b|telephone|\bnumeros?\b|\be?-?mails?\b|"
    r"\bcontact|coordonnees|\bou (est|se trouve|se situe|sont)\b"
)


def _contact_place(content):
    """Campus et adresse, ou ville pour un passage qui en regroupe plusieurs."""
    if content.startswith(CITY_PREFIX):
        return content[len(CITY_PREFIX):].split(" :")[0]
    if content.startswith(CONTACT_PREFIX):
        return content[len(CONTACT_PREFIX):].split("Tél")[0]
    return None


def focus_contacts(question, documents):
    """Pour une question de contact, garde les campus que la question cite."""
    if not CONTACT_QUESTION.search(_normalize(question)):
        return documents

    generic = _words("campus centre adresse téléphone rue avenue")
    asked = _words(question) - generic
    scores = [
        len(asked & _words(_contact_place(d["content"]) or ""))
        for d in documents
    ]
    best = max(scores, default=0)
    if best == 0:
        return documents

    named = [d for d, score in zip(documents, scores) if score == best]
    cities = [d for d in named if d["content"].startswith(CITY_PREFIX)]
    return cities or named


def contact_answer(question, documents):
    """Recopie les coordonnées : le LLM peut oublier ou déformer un numéro."""
    if not CONTACT_QUESTION.search(_normalize(question)) or not all(
        _contact_place(d["content"]) for d in documents
    ):
        return None
    return "\n".join(
        d["content"].split(":\n", 1)[1]
        if d["content"].startswith(CITY_PREFIX)
        else "- " + d["content"][len(CONTACT_PREFIX):]
        for d in documents
    )


def _key(item):
    """Partie d'un élément qui suffit à le reconnaître dans une réponse."""
    return _normalize(re.split(r" \(| / | École | Institut ", item)[0])


def _cites(text, item):
    """Cherche un mot entier : « RMA » n'est pas dans « information »."""
    key, text = (re.sub(r"\b(la|le|les) |\bl'", "", t)
                 for t in (_key(item), text))
    return re.search(rf"(?<!\w){re.escape(key)}(?!\w)", text)


def complete_list(question, answer, documents):
    """Ajoute à la réponse les éléments de liste oubliés par le LLM.

    La liste utilisée est celle, parmi les passages récupérés, que la réponse
    cite le plus. Rien n'est ajouté si la réponse ne cite aucun élément, ou
    si elle en cite moins de trois sans que la question demande une liste
    (exemple : « L'EMSI est-elle partenaire de Bosch ? »).
    """
    text = _normalize(answer)
    best, best_score = [], (0, 0)
    for rank, document in enumerate(documents):
        title, *items = document["content"].split("\n- ")
        # « EMSI » figure dans presque toutes les réponses : ce nom ne compte
        # que si la liste est le passage le plus proche de la question.
        count = sum(
            bool(_cites(text, item)) for item in items
            if rank == 0 or _key(item) != "emsi"
        )
        # À égalité, la liste dont le titre ressemble le plus à la question.
        score = (count, _similar_words(question, title))
        if count and score > best_score:
            best, best_score = items, score

    if best_score[0] < 3 and not LIST_QUESTION.search(_normalize(question)):
        return answer

    missing = [item for item in best if not _cites(text, item)]
    if not missing:
        return answer
    return answer.rstrip() + "\n- " + "\n- ".join(missing)
