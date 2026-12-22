"""python -m unittest test_brochure_lists"""
import unittest

from brochure_lists import (
    ACADEMIC_PARTNERS, HONORIS_MEMBERS, PARTNER_COMPANIES, PASSAGES,
    CITY_PREFIX, CONTACT_PREFIX, complete_list, contact_answer,
    contact_passages, correct_spelling, focus_contacts,
)



def passage(start):
    return next(
        {"page_number": page, "content": text}
        for page, text in PASSAGES if text.startswith(start)
    )


COMPANIES = passage("Entreprises partenaires")
HONORIS = passage("Écoles et universités du réseau")
ACADEMIC = passage("Universités et écoles partenaires")


class CompleteListTest(unittest.TestCase):
    def test_adds_missing_company(self):
        answer = "- " + "\n- ".join(
            c for c in PARTNER_COMPANIES if c != "Saham Bank"
        )
        result = complete_list("entreprise partenaire ?", answer, [COMPANIES])
        self.assertEqual(result, answer + "\n- Saham Bank")

    def test_complete_answer_is_unchanged(self):
        answer = ", ".join(PARTNER_COMPANIES)
        self.assertEqual(
            complete_list("Quelles entreprises ?", answer, [COMPANIES]), answer
        )

    def test_yes_no_question_is_unchanged(self):
        answer = "Oui, Bosch est partenaire de l'EMSI."
        question = "L'EMSI est-elle partenaire de Bosch ?"
        self.assertEqual(
            complete_list(question, answer, [COMPANIES]), answer
        )

    def test_unavailable_answer_is_unchanged(self):
        answer = (
            "Cette information n'est pas disponible dans la brochure EMSI."
        )
        self.assertEqual(
            complete_list("Quels sont les frais ?", answer, [COMPANIES]),
            answer,
        )

    def test_uses_the_most_cited_list(self):
        answer = "ENSTA Bretagne, CentraleSupélec et ESPRIT"
        result = complete_list(
            "Quelles écoles partenaires ?", answer, [HONORIS, ACADEMIC]
        )
        self.assertIn("Université de Lorraine", result)
        self.assertNotIn(HONORIS_MEMBERS[-1], result)

    def test_spelling(self):
        self.assertEqual(
            correct_spelling("universite partenair de lemsi"),
            "université partenaire de l'EMSI",
        )

    def test_contacts_of_the_named_campus_only(self):
        documents = [
            {"content": CONTACT_PREFIX + "MARRAKECH CENTRE Route de Safi Tél"},
            {"content": CONTACT_PREFIX + "TANGER Angle rue Omar Tél"},
            {"content": "Villes des campus"},
        ]
        self.assertEqual(
            focus_contacts("adresse du campus de tanger ?", documents),
            documents[1:2],
        )
        self.assertEqual(
            focus_contacts("combien de campus ?", documents), documents
        )

    def test_whole_city_unless_a_campus_is_named(self):
        documents = [{"content": c} for c in contact_passages(
            "RABAT RABAT AGDAL 1 Imm 52 Tél : 1\nRABAT SOUISSI Rue Z Tél : 2\n"
            "FÈS 5, Av. Lalla Aicha Tél : 3", 39,
        )]
        city = focus_contacts("adresses des campus de rabat", documents)
        self.assertTrue(city[0]["content"].startswith(CITY_PREFIX))
        self.assertEqual(
            contact_answer("adresses des campus de rabat", city),
            "- RABAT AGDAL 1 Imm 52 Tél : 1\n- RABAT SOUISSI Rue Z Tél : 2",
        )
        question = "numéro du campus rabat souissi"
        self.assertEqual(
            contact_answer(question, focus_contacts(question, documents)),
            "- RABAT SOUISSI Rue Z Tél : 2",
        )
        question = "adresse de fès"
        self.assertEqual(
            contact_answer(question, focus_contacts(question, documents)),
            "- FÈS 5, Av. Lalla Aicha Tél : 3",
        )

    def test_article_does_not_hide_an_item(self):
        options = passage("Options (spécialisations) de la filière Génie Fin")
        result = complete_list(
            "options de génie financier", "L'Actuariat et la Finance.",
            [options],
        )
        self.assertIn("Corporate Finance", result)

    def test_list_sizes(self):
        self.assertEqual(len(set(PARTNER_COMPANIES)), 37)
        self.assertEqual(len(set(ACADEMIC_PARTNERS)), 7)


if __name__ == "__main__":
    unittest.main()
