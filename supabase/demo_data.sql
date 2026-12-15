-- =====================================================================
-- VulnScan : DONNÉES DE DÉMONSTRATION, adaptées à VOS tables Supabase
-- (colonnes : slug, latest_version, is_active, is_required,
--  affected_version_rules ...)
--
-- À coller UNE SEULE FOIS dans Supabase > SQL Editor, puis cliquer Run.
-- Il peut être relancé sans créer de doublons.
--
-- Ce script ne supprime rien : il AJOUTE seulement des colonnes
-- (platform, version, package_id) et la table catalog_meta, puis les
-- 3 logiciels de test et la faille fictive.
-- =====================================================================

-- 1. Colonnes ajoutées à software_signatures ---------------------------
--    version    : version précise décrite par la signature
--    package_id : identifiant commun à toutes les versions d'un logiciel
--    platform   : windows | linux | all
ALTER TABLE public.software_signatures
  ADD COLUMN IF NOT EXISTS platform   TEXT NOT NULL DEFAULT 'windows',
  ADD COLUMN IF NOT EXISTS version    TEXT,
  ADD COLUMN IF NOT EXISTS package_id TEXT;

-- 2. Version du catalogue (mise à jour intelligente) -------------------
CREATE TABLE IF NOT EXISTS public.catalog_meta (
  id         INTEGER PRIMARY KEY CHECK (id = 1),
  version    INTEGER NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.catalog_meta (id, version) VALUES (1, 1)
ON CONFLICT (id) DO NOTHING;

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

ALTER TABLE public.catalog_meta ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated meta read" ON public.catalog_meta;
CREATE POLICY "Authenticated meta read"
ON public.catalog_meta FOR SELECT TO authenticated USING (true);

-- 3. Logiciels de test, faille fictive et lien -------------------------
DO $$
DECLARE
  sid UUID;
  vid UUID;
BEGIN
  -- Acme Editor 1.0.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'acme-editor-1.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('acme-editor-1.0.0', 'Acme Editor', 'Acme Corp',
       'Signature de démonstration', '1.0.0', '1.0.0',
       'acme-editor', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required)
    VALUES
      (sid, 'acmeeditor.exe', 'file', TRUE),
      (sid, 'config', 'directory', TRUE),
      (sid, 'lib', 'directory', TRUE),
      (sid, 'config/default.ini', 'file', TRUE),
      (sid, 'lib/core.dll', 'file', TRUE);
  END IF;

  -- Acme Editor 2.0.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'acme-editor-2.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('acme-editor-2.0.0', 'Acme Editor', 'Acme Corp',
       'Signature de démonstration', '2.0.0', '2.0.0',
       'acme-editor', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required)
    VALUES
      (sid, 'acmeeditor.exe', 'file', TRUE),
      (sid, 'config', 'directory', TRUE),
      (sid, 'lib', 'directory', TRUE),
      (sid, 'config/default.ini', 'file', TRUE),
      (sid, 'lib/core.dll', 'file', TRUE),
      (sid, 'lib/security.dll', 'file', TRUE);
  END IF;

  -- Acme Editor 3.0.0 (première version non vulnérable)
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'acme-editor-3.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('acme-editor-3.0.0', 'Acme Editor', 'Acme Corp',
       'Signature de démonstration', '3.0.0', '3.0.0',
       'acme-editor', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required)
    VALUES
      (sid, 'acmeeditor.exe', 'file', TRUE),
      (sid, 'config', 'directory', TRUE),
      (sid, 'lib', 'directory', TRUE),
      (sid, 'config/default.ini', 'file', TRUE),
      (sid, 'lib/core.dll', 'file', TRUE),
      (sid, 'lib/security.dll', 'file', TRUE),
      (sid, 'lib/updater.dll', 'file', TRUE);
  END IF;

  -- FastZip 3.2.1
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'fastzip-3.2.1') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('fastzip-3.2.1', 'FastZip', 'FastSoft',
       'Signature de démonstration', '3.2.1', '3.2.1',
       'fastzip', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required)
    VALUES
      (sid, 'fastzip.exe', 'file', TRUE),
      (sid, 'resources', 'directory', TRUE),
      (sid, 'resources/lang_en.dat', 'file', TRUE),
      (sid, 'resources/lang_fr.dat', 'file', TRUE);
  END IF;

  -- Faille fictive : vulnérables = versions 0 à 2.x ; non vulnérables = 3.0.0 et plus
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0001';

  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0001', 'Dépassement de mémoire dans core.dll',
       'Faille fictive pour la démonstration.', 'critical',
       '["0..2", "safe:3.0.0.."]'::jsonb, '3.0.0',
       'https://example.com/acme/securite', 'demo')
    RETURNING id INTO vid;
  END IF;

  -- Lien : la faille concerne toutes les signatures d'Acme Editor
  -- (les plages de versions décident ensuite quelle version est touchée).
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid
  FROM public.software_signatures s
  WHERE s.package_id = 'acme-editor'
    AND NOT EXISTS (
      SELECT 1 FROM public.signature_vulnerabilities l
      WHERE l.signature_id = s.id AND l.vulnerability_id = vid
    );
END $$;
