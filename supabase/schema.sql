-- =====================================================================
-- VulnScan : schéma Supabase (PostgreSQL) = structure RÉELLE de l'application
--
-- Pour une base Supabase NEUVE (celle de l'enseignant), dans cet ordre :
--   1. supabase/schema.sql                  (ce fichier : tables, triggers, RLS)
--   2. supabase/add_signature_function.sql  (fonction d'ajout de signature)
--   3. supabase/demo_data.sql               (signatures et failles de démonstration)
--   4. supabase/demo_data_10_logiciels.sql  (facultatif : 10 logiciels de plus)
--
-- Sûr à relancer : rien n'est supprimé.
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Tables ------------------------------------------------------------

-- Un logiciel dans UNE version précise : une version = une signature.
CREATE TABLE IF NOT EXISTS public.software_signatures (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug           TEXT NOT NULL UNIQUE,            -- package_id + '-' + version
    software_name  TEXT NOT NULL,
    vendor         TEXT,
    description    TEXT,
    latest_version TEXT,
    version        TEXT,                            -- version décrite par la signature
    package_id     TEXT,                            -- identifiant commun aux versions
    platform       TEXT NOT NULL DEFAULT 'windows', -- windows | linux | all
    cpe            TEXT,                            -- cpe:2.3:a:<éditeur>:<produit>
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Fichiers et dossiers qui composent la signature.
CREATE TABLE IF NOT EXISTS public.signature_items (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    signature_id  UUID NOT NULL
                  REFERENCES public.software_signatures(id) ON DELETE CASCADE,
    relative_path TEXT NOT NULL,                    -- relatif à la racine d'installation
    item_type     TEXT NOT NULL CHECK (item_type IN ('file', 'directory')),
    is_required   BOOLEAN NOT NULL DEFAULT TRUE,
    sha256        TEXT                              -- optionnel (fichiers seulement)
);

CREATE TABLE IF NOT EXISTS public.vulnerabilities (
    id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cve_id                 TEXT UNIQUE,
    title                  TEXT NOT NULL,
    description            TEXT,
    severity               TEXT NOT NULL DEFAULT 'unknown',
    -- Plages de versions, ex. ["0..2", "safe:3.0.0.."] (voir README)
    affected_version_rules JSONB NOT NULL DEFAULT '[]'::jsonb,
    fixed_version          TEXT,
    official_url           TEXT,
    source                 TEXT,
    affected_cpe           TEXT,                    -- produit visé par la faille
    created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Association plusieurs-à-plusieurs.
CREATE TABLE IF NOT EXISTS public.signature_vulnerabilities (
    signature_id     UUID NOT NULL
                     REFERENCES public.software_signatures(id) ON DELETE CASCADE,
    vulnerability_id UUID NOT NULL
                     REFERENCES public.vulnerabilities(id) ON DELETE CASCADE,
    PRIMARY KEY (signature_id, vulnerability_id)
);

-- Version du catalogue : l'application la compare à sa copie locale pour
-- savoir si un téléchargement est nécessaire.
CREATE TABLE IF NOT EXISTS public.catalog_meta (
    id         INTEGER PRIMARY KEY CHECK (id = 1),
    version    INTEGER NOT NULL DEFAULT 1,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.catalog_meta (id, version) VALUES (1, 1)
ON CONFLICT (id) DO NOTHING;

CREATE INDEX IF NOT EXISTS idx_items_signature
    ON public.signature_items (signature_id);

-- 2. Version du catalogue incrémentée à chaque modification ------------

CREATE OR REPLACE FUNCTION public.bump_catalog_version()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE public.catalog_meta
    SET version = version + 1, updated_at = NOW()
    WHERE id = 1;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_bump_signatures ON public.software_signatures;
CREATE TRIGGER trg_bump_signatures
AFTER INSERT OR UPDATE OR DELETE ON public.software_signatures
FOR EACH STATEMENT EXECUTE FUNCTION public.bump_catalog_version();

DROP TRIGGER IF EXISTS trg_bump_items ON public.signature_items;
CREATE TRIGGER trg_bump_items
AFTER INSERT OR UPDATE OR DELETE ON public.signature_items
FOR EACH STATEMENT EXECUTE FUNCTION public.bump_catalog_version();

DROP TRIGGER IF EXISTS trg_bump_vulnerabilities ON public.vulnerabilities;
CREATE TRIGGER trg_bump_vulnerabilities
AFTER INSERT OR UPDATE OR DELETE ON public.vulnerabilities
FOR EACH STATEMENT EXECUTE FUNCTION public.bump_catalog_version();

DROP TRIGGER IF EXISTS trg_bump_links ON public.signature_vulnerabilities;
CREATE TRIGGER trg_bump_links
AFTER INSERT OR UPDATE OR DELETE ON public.signature_vulnerabilities
FOR EACH STATEMENT EXECUTE FUNCTION public.bump_catalog_version();

-- 3. Sécurité (RLS) : lecture seule pour les utilisateurs connectés ----
--    Les écritures passent uniquement par la fonction add_signature.

ALTER TABLE public.software_signatures       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.signature_items           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vulnerabilities           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.signature_vulnerabilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.catalog_meta              ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated signature read" ON public.software_signatures;
CREATE POLICY "Authenticated signature read"
ON public.software_signatures FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Authenticated item read" ON public.signature_items;
CREATE POLICY "Authenticated item read"
ON public.signature_items FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Authenticated vulnerability read" ON public.vulnerabilities;
CREATE POLICY "Authenticated vulnerability read"
ON public.vulnerabilities FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Authenticated link read" ON public.signature_vulnerabilities;
CREATE POLICY "Authenticated link read"
ON public.signature_vulnerabilities FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Authenticated meta read" ON public.catalog_meta;
CREATE POLICY "Authenticated meta read"
ON public.catalog_meta FOR SELECT TO authenticated USING (true);
