import os
from pathlib import Path

from dotenv import load_dotenv
from supabase import create_client

load_dotenv(Path(__file__).parent / ".env")

SUPABASE_KEY = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")

# None tant que la clé n'est pas renseignée : le RAG utilise l'index local.
supabase = (
    create_client(os.environ["SUPABASE_URL"], SUPABASE_KEY)
    if SUPABASE_KEY and not SUPABASE_KEY.startswith("VOTRE_")
    else None
)
