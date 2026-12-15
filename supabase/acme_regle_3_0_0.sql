-- =====================================================================
-- VulnScan : Acme Editor - « aucune vulnérabilité à partir de 3.0.0 »
--
-- Pour une base DÉJÀ remplie par demo_data.sql.
--   * Faille TEST-2026-0001 : vulnérables = versions 0 à 2.x,
--     non vulnérables = 3.0.0 et plus ; version corrigée = 3.0.0.
--   * Ajoute la signature Acme Editor 3.0.0.
-- Sûr à relancer. Après exécution : cliquer sur « Synchroniser ».
-- =====================================================================

ALTER TABLE public.software_signatures ADD COLUMN IF NOT EXISTS cpe TEXT;
ALTER TABLE public.vulnerabilities ADD COLUMN IF NOT EXISTS affected_cpe TEXT;

UPDATE public.vulnerabilities
SET affected_version_rules = '["0..2", "safe:3.0.0.."]'::jsonb,
    fixed_version = '3.0.0'
WHERE cve_id = 'TEST-2026-0001';

DO $$
DECLARE
  sid UUID;
  vid UUID;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures
                 WHERE slug = 'acme-editor-3.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version,
       package_id, platform, cpe)
    VALUES
      ('acme-editor-3.0.0', 'Acme Editor', 'Acme Corp',
       'Signature de démonstration', '3.0.0', '3.0.0',
       'acme-editor', 'windows',
       (SELECT cpe FROM public.software_signatures
        WHERE package_id = 'acme-editor' AND cpe IS NOT NULL LIMIT 1))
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

  SELECT id INTO vid FROM public.vulnerabilities
  WHERE cve_id = 'TEST-2026-0001';

  IF vid IS NOT NULL THEN
    INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
    SELECT s.id, vid
    FROM public.software_signatures s
    WHERE s.package_id = 'acme-editor'
      AND NOT EXISTS (
        SELECT 1 FROM public.signature_vulnerabilities l
        WHERE l.signature_id = s.id AND l.vulnerability_id = vid
      );
  END IF;
END $$;
