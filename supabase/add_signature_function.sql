-- =====================================================================
-- VulnScan : CPE + fonction « add_signature » (à exécuter dans Supabase)
--
-- 1) Ajoute l'identifiant normalisé de produit (CPE) :
--      software_signatures.cpe        (produit d'une signature)
--      vulnerabilities.affected_cpe   (produit visé par une faille)
-- 2) Renseigne ces colonnes pour les données déjà présentes.
-- 3) (Re)crée la fonction add_signature utilisée par l'application.
--
-- Prérequis : demo_data.sql déjà exécuté.
-- Sûr à relancer : rien n'est supprimé ni dupliqué.
-- =====================================================================

ALTER TABLE public.software_signatures
  ADD COLUMN IF NOT EXISTS cpe TEXT;

ALTER TABLE public.vulnerabilities
  ADD COLUMN IF NOT EXISTS affected_cpe TEXT;

-- Signatures existantes : cpe:2.3:a:<éditeur>:<produit> (éditeur inconnu = *)
UPDATE public.software_signatures
SET cpe = 'cpe:2.3:a:'
  || COALESCE(
       NULLIF(trim(both '_' from regexp_replace(lower(COALESCE(vendor, '')),
                                                 '[^a-z0-9]+', '_', 'g')), ''),
       '*')
  || ':'
  || trim(both '_' from regexp_replace(lower(package_id), '[^a-z0-9]+', '_', 'g'))
WHERE cpe IS NULL
  AND package_id IS NOT NULL
  AND package_id <> '';

-- Failles existantes : même produit que la signature à laquelle elles sont liées
UPDATE public.vulnerabilities v
SET affected_cpe = s.cpe
FROM public.signature_vulnerabilities sv
JOIN public.software_signatures s ON s.id = sv.signature_id
WHERE sv.vulnerability_id = v.id
  AND v.affected_cpe IS NULL
  AND s.cpe IS NOT NULL;

CREATE OR REPLACE FUNCTION public.add_signature(payload jsonb)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slug      text;
  v_sid       uuid;
  v_vid       uuid;
  v_vuln      jsonb;
  v_items     jsonb;
  v_platform  text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Connexion requise';
  END IF;

  v_items    := payload -> 'items';
  v_platform := COALESCE(payload ->> 'platform', 'windows');

  IF COALESCE(payload ->> 'software_name', '') = ''
     OR COALESCE(payload ->> 'version', '') = ''
     OR COALESCE(payload ->> 'package_id', '') = '' THEN
    RAISE EXCEPTION 'Nom, version et identifiant sont obligatoires';
  END IF;

  IF v_platform NOT IN ('windows', 'linux', 'all') THEN
    RAISE EXCEPTION 'Plateforme invalide';
  END IF;

  IF v_items IS NULL OR jsonb_typeof(v_items) <> 'array'
     OR jsonb_array_length(v_items) = 0
     OR jsonb_array_length(v_items) > 500 THEN
    RAISE EXCEPTION 'La signature doit contenir entre 1 et 500 éléments';
  END IF;

  v_slug := (payload ->> 'package_id') || '-' || (payload ->> 'version');

  SELECT id INTO v_sid FROM software_signatures WHERE slug = v_slug;

  IF v_sid IS NOT NULL THEN
    RETURN 'exists';
  END IF;

  INSERT INTO software_signatures
    (slug, software_name, vendor, latest_version, version,
     package_id, platform, is_active, cpe)
  VALUES
    (v_slug, payload ->> 'software_name', NULLIF(payload ->> 'vendor', ''),
     payload ->> 'version', payload ->> 'version',
     payload ->> 'package_id', v_platform, TRUE,
     NULLIF(payload ->> 'cpe', ''))
  RETURNING id INTO v_sid;

  INSERT INTO signature_items
    (signature_id, relative_path, item_type, is_required, sha256)
  SELECT v_sid,
         e ->> 'path',
         CASE WHEN e ->> 'type' = 'directory' THEN 'directory' ELSE 'file' END,
         TRUE,
         NULLIF(e ->> 'sha256', '')
  FROM jsonb_array_elements(v_items) AS e
  WHERE COALESCE(e ->> 'path', '') <> '';

  v_vuln := payload -> 'vulnerability';

  IF v_vuln IS NOT NULL AND jsonb_typeof(v_vuln) = 'object' THEN
    SELECT id INTO v_vid FROM vulnerabilities WHERE cve_id = v_vuln ->> 'cve_id';

    IF v_vid IS NULL THEN
      INSERT INTO vulnerabilities
        (cve_id, title, description, severity, affected_version_rules,
         fixed_version, official_url, source, affected_cpe)
      VALUES
        (v_vuln ->> 'cve_id', v_vuln ->> 'title', v_vuln ->> 'title',
         COALESCE(v_vuln ->> 'severity', 'unknown'),
         CASE
           WHEN jsonb_typeof(v_vuln -> 'affected_versions') = 'array'
             THEN v_vuln -> 'affected_versions'
           ELSE jsonb_build_array(v_vuln ->> 'affected_versions')
         END,
         NULLIF(v_vuln ->> 'fixed_version', ''),
         NULLIF(v_vuln ->> 'official_url', ''),
         'application', NULLIF(payload ->> 'cpe', ''))
      RETURNING id INTO v_vid;
    END IF;

    INSERT INTO signature_vulnerabilities (signature_id, vulnerability_id)
    SELECT v_sid, v_vid
    WHERE NOT EXISTS (
      SELECT 1 FROM signature_vulnerabilities l
      WHERE l.signature_id = v_sid AND l.vulnerability_id = v_vid
    );
  END IF;

  RETURN 'created';
END;
$$;

REVOKE ALL ON FUNCTION public.add_signature(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_signature(jsonb) TO authenticated;

-- Option (recommandé pour la mise en ligne) : réserver l'ajout à votre
-- compte seulement. Ajoutez après « Connexion requise » :
--   IF auth.jwt() ->> 'email' <> 'votre@email.com' THEN
--     RAISE EXCEPTION 'Réservé à l''administrateur';
--   END IF;
