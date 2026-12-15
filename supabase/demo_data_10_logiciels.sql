-- =====================================================================
-- VulnScan : 8 logiciels de test supplémentaires (adapté à vos tables)
-- À coller UNE SEULE FOIS dans Supabase > SQL Editor, puis Run.
-- À lancer APRÈS demo_data.sql. Relançable sans doublons.
-- =====================================================================

DO $$
DECLARE
  sid UUID;
  vid UUID;
BEGIN
  -- PixelView 4.1.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'pixelview-4.1.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('pixelview-4.1.0', 'PixelView', 'PixelSoft', 'Signature de démonstration',
       '4.1.0', '4.1.0', 'pixelview', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'codecs', 'directory', TRUE, NULL),
      (sid, 'locale', 'directory', TRUE, NULL),
      (sid, 'pixelview.exe', 'file', TRUE, NULL),
      (sid, 'codecs/jpeg.dll', 'file', TRUE, NULL),
      (sid, 'codecs/png.dll', 'file', TRUE, NULL),
      (sid, 'locale/fr.dat', 'file', TRUE, NULL);
  END IF;

  -- PixelView 4.3.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'pixelview-4.3.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('pixelview-4.3.0', 'PixelView', 'PixelSoft', 'Signature de démonstration',
       '4.3.0', '4.3.0', 'pixelview', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'codecs', 'directory', TRUE, NULL),
      (sid, 'locale', 'directory', TRUE, NULL),
      (sid, 'pixelview.exe', 'file', TRUE, NULL),
      (sid, 'security', 'directory', TRUE, NULL),
      (sid, 'codecs/jpeg.dll', 'file', TRUE, NULL),
      (sid, 'codecs/png.dll', 'file', TRUE, NULL),
      (sid, 'codecs/webp.dll', 'file', TRUE, NULL),
      (sid, 'locale/fr.dat', 'file', TRUE, NULL),
      (sid, 'security/patch_4_2.dat', 'file', TRUE, NULL);
  END IF;

  -- NetChat 1.8.2
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'netchat-1.8.2') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('netchat-1.8.2', 'NetChat', 'NetCorp', 'Signature de démonstration',
       '1.8.2', '1.8.2', 'netchat', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'net', 'directory', TRUE, NULL),
      (sid, 'netchat.exe', 'file', TRUE, NULL),
      (sid, 'ui', 'directory', TRUE, NULL),
      (sid, 'net/proto.dll', 'file', TRUE, NULL),
      (sid, 'net/tls.dll', 'file', TRUE, NULL),
      (sid, 'ui/theme.dat', 'file', TRUE, NULL);
  END IF;

  -- NetChat 1.9.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'netchat-1.9.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('netchat-1.9.0', 'NetChat', 'NetCorp', 'Signature de démonstration',
       '1.9.0', '1.9.0', 'netchat', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'net', 'directory', TRUE, NULL),
      (sid, 'netchat.exe', 'file', TRUE, NULL),
      (sid, 'ui', 'directory', TRUE, NULL),
      (sid, 'net/proto.dll', 'file', TRUE, NULL),
      (sid, 'net/tls.dll', 'file', TRUE, NULL),
      (sid, 'net/tls_fix.dll', 'file', TRUE, NULL),
      (sid, 'ui/theme.dat', 'file', TRUE, NULL);
  END IF;

  -- SafeVault 2.0.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'safevault-2.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('safevault-2.0.0', 'SafeVault', 'VaultWorks', 'Signature de démonstration',
       '2.0.0', '2.0.0', 'safevault', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'crypto', 'directory', TRUE, NULL),
      (sid, 'data', 'directory', TRUE, NULL),
      (sid, 'safevault.exe', 'file', TRUE, NULL),
      (sid, 'crypto/aes.dll', 'file', TRUE, NULL),
      (sid, 'data/vault.schema', 'file', TRUE, NULL);
  END IF;

  -- SafeVault 2.1.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'safevault-2.1.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('safevault-2.1.0', 'SafeVault', 'VaultWorks', 'Signature de démonstration',
       '2.1.0', '2.1.0', 'safevault', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'crypto', 'directory', TRUE, NULL),
      (sid, 'data', 'directory', TRUE, NULL),
      (sid, 'safevault.exe', 'file', TRUE, NULL),
      (sid, 'crypto/aes.dll', 'file', TRUE, NULL),
      (sid, 'crypto/argon2.dll', 'file', TRUE, NULL),
      (sid, 'data/vault.schema', 'file', TRUE, NULL);
  END IF;

  -- MediaBox 7.0.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'mediabox-7.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('mediabox-7.0.0', 'MediaBox', 'MediaCorp', 'Signature de démonstration',
       '7.0.0', '7.0.0', 'mediabox', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'mediabox.exe', 'file', TRUE, NULL),
      (sid, 'plugins', 'directory', TRUE, NULL),
      (sid, 'plugins/audio.dll', 'file', TRUE, NULL),
      (sid, 'plugins/video.dll', 'file', TRUE, NULL);
  END IF;

  -- DocReader 3.0.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'docreader-3.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('docreader-3.0.0', 'DocReader', 'ReadSoft', 'Signature de démonstration',
       '3.0.0', '3.0.0', 'docreader', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'docreader.exe', 'file', TRUE, '2e9bdcc09e815118a2dbe22d9d84ba022a7e5d52c7e7d53e2321d44f813a4bd7'),
      (sid, 'render', 'directory', TRUE, NULL),
      (sid, 'render/epub.dll', 'file', TRUE, NULL),
      (sid, 'render/pdf.dll', 'file', TRUE, NULL);
  END IF;

  -- LegacyFTP 1.0.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'legacyftp-1.0.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('legacyftp-1.0.0', 'LegacyFTP', 'OldNet', 'Signature de démonstration',
       '1.0.0', '1.0.0', 'legacyftp', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'ftp', 'directory', TRUE, NULL),
      (sid, 'legacyftp.exe', 'file', TRUE, NULL),
      (sid, 'readme.txt', 'file', TRUE, NULL),
      (sid, 'ftp/core.dll', 'file', TRUE, NULL);
  END IF;

  -- CodeNote 2.2.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'codenote-2.2.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('codenote-2.2.0', 'CodeNote', 'NoteLab', 'Signature de démonstration',
       '2.2.0', '2.2.0', 'codenote', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'codenote.exe', 'file', TRUE, NULL),
      (sid, 'editor', 'directory', TRUE, NULL),
      (sid, 'plugins', 'directory', TRUE, NULL),
      (sid, 'editor/engine.dll', 'file', TRUE, NULL),
      (sid, 'editor/syntax.dat', 'file', TRUE, NULL),
      (sid, 'plugins/git.dll', 'file', TRUE, NULL);
  END IF;

  -- PDFTools 6.1.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'pdftools-6.1.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('pdftools-6.1.0', 'PDFTools', 'PaperWorks', 'Signature de démonstration',
       '6.1.0', '6.1.0', 'pdftools', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'lib', 'directory', TRUE, NULL),
      (sid, 'pdftools.exe', 'file', TRUE, NULL),
      (sid, 'lib/fonts.dll', 'file', TRUE, NULL),
      (sid, 'lib/pdfcore.dll', 'file', TRUE, NULL);
  END IF;

  -- PDFTools 6.2.0
  IF NOT EXISTS (SELECT 1 FROM public.software_signatures WHERE slug = 'pdftools-6.2.0') THEN
    INSERT INTO public.software_signatures
      (slug, software_name, vendor, description, latest_version, version, package_id, platform)
    VALUES
      ('pdftools-6.2.0', 'PDFTools', 'PaperWorks', 'Signature de démonstration',
       '6.2.0', '6.2.0', 'pdftools', 'windows')
    RETURNING id INTO sid;

    INSERT INTO public.signature_items
      (signature_id, relative_path, item_type, is_required, sha256)
    VALUES
      (sid, 'lib', 'directory', TRUE, NULL),
      (sid, 'pdftools.exe', 'file', TRUE, NULL),
      (sid, 'lib/fonts.dll', 'file', TRUE, NULL),
      (sid, 'lib/pdfcore.dll', 'file', TRUE, NULL),
      (sid, 'lib/sandbox.dll', 'file', TRUE, NULL);
  END IF;

  -- TEST-2026-0002
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0002';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0002', 'Exécution de code via image PNG piégée', 'Faille fictive pour la démonstration.', 'high',
       '[">=4.0 <4.2"]'::jsonb, '4.2.0',
       'https://example.com/pixelview/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'pixelview'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0003
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0003';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0003', 'Chiffrement TLS désactivé dans NetChat', 'Faille fictive pour la démonstration.', 'critical',
       '["1.8.2, 1.8.3"]'::jsonb, '1.9.0',
       'https://example.com/netchat/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'netchat'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0004
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0004';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0004', 'Mot de passe maître exposé en mémoire', 'Faille fictive pour la démonstration.', 'medium',
       '["<2.1.0"]'::jsonb, '2.1.0',
       'https://example.com/safevault/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'safevault'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0005
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0005';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0005', 'Lecture de fichier hors dossier par un plugin', 'Faille fictive pour la démonstration.', 'low',
       '["<7.5"]'::jsonb, '7.5.0',
       'https://example.com/mediabox/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'mediabox'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0006
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0006';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0006', 'Authentification FTP sans chiffrement (logiciel abandonné)', 'Faille fictive pour la démonstration.', 'critical',
       '["*"]'::jsonb, NULL,
       'https://example.com/legacyftp/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'legacyftp'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0007
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0007';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0007', 'Injection de commande dans le moteur d’édition', 'Faille fictive pour la démonstration.', 'high',
       '["<2.3.0"]'::jsonb, '2.3.0',
       'https://example.com/codenote/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'codenote'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0008
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0008';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0008', 'Fuite de données par le module de coloration', 'Faille fictive pour la démonstration.', 'medium',
       '[">=2.0 <2.2.5"]'::jsonb, '2.2.5',
       'https://example.com/codenote/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'codenote'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

  -- TEST-2026-0009
  SELECT id INTO vid FROM public.vulnerabilities WHERE cve_id = 'TEST-2026-0009';
  IF vid IS NULL THEN
    INSERT INTO public.vulnerabilities
      (cve_id, title, description, severity, affected_version_rules,
       fixed_version, official_url, source)
    VALUES
      ('TEST-2026-0009', 'Dépassement de tampon dans pdfcore.dll', 'Faille fictive pour la démonstration.', 'medium',
       '["<6.2.0"]'::jsonb, '6.2.0',
       'https://example.com/pdftools/securite', 'demo')
    RETURNING id INTO vid;
  END IF;
  INSERT INTO public.signature_vulnerabilities (signature_id, vulnerability_id)
  SELECT s.id, vid FROM public.software_signatures s
  WHERE s.package_id = 'pdftools'
    AND NOT EXISTS (SELECT 1 FROM public.signature_vulnerabilities l
                    WHERE l.signature_id = s.id AND l.vulnerability_id = vid);

END $$;
