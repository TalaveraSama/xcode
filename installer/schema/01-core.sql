-- ===========================================================================
--  01-core.sql  |  esquema generado por tools/gen_schema.py
-- ---------------------------------------------------------------------------
--  Tablas: access_codes, languages, output_formats, profiles, providers, providers_streams
--  Derivado del codigo PHP incluido en decoded/ (Apache-2.0).
--  NO editar a mano: regenerar con `python3 tools/gen_schema.py`.
--
--  Los tipos son deliberadamente permisivos (varchar/mediumtext) para aceptar
--  cualquier dato que el panel escriba. Los indices cubren las claves ajenas
--  mas usadas.
-- ===========================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- access_codes
CREATE TABLE IF NOT EXISTS `access_codes` (
  `access_code` varchar(255) NULL DEFAULT NULL,
  `access_codes` varchar(512) NULL DEFAULT NULL,
  `code` varchar(255) NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `enabled` int(11) NULL DEFAULT NULL,
  `groups` mediumtext NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `login_ip` varchar(64) NULL DEFAULT NULL,
  `login_logs` varchar(512) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `user_id` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  `users` varchar(512) NULL DEFAULT NULL,
  `whitelist` mediumtext NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `code` (`code`),
  KEY `user_id` (`user_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- languages
CREATE TABLE IF NOT EXISTS `languages` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `key` varchar(255) NULL DEFAULT NULL,
  `languages` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- output_formats
CREATE TABLE IF NOT EXISTS `output_formats` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `access_output_id` int(11) NULL DEFAULT NULL,
  `device_key` varchar(255) NULL DEFAULT NULL,
  `output_devices` mediumtext NULL DEFAULT NULL,
  `output_formats` mediumtext NULL DEFAULT NULL,
  `output_key` mediumtext NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `access_output_id` (`access_output_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- profiles
CREATE TABLE IF NOT EXISTS `profiles` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `profile_id` int(11) NULL DEFAULT NULL,
  `profiles` varchar(512) NULL DEFAULT NULL,
  `server_stream_id` int(11) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `streams_servers` varchar(512) NULL DEFAULT NULL,
  `streams_types` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `profile_id` (`profile_id`),
  KEY `server_stream_id` (`server_stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- providers
CREATE TABLE IF NOT EXISTS `providers` (
  `category_array` varchar(512) NULL DEFAULT NULL,
  `channel_id` int(11) NULL DEFAULT NULL,
  `data` mediumtext NULL DEFAULT NULL,
  `enabled` int(11) NULL DEFAULT NULL,
  `hls` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ip` varchar(64) NULL DEFAULT NULL,
  `last_changed` int(11) NULL DEFAULT NULL,
  `legacy` tinyint(1) NULL DEFAULT '0',
  `name` varchar(255) NULL DEFAULT NULL,
  `password` varchar(255) NULL DEFAULT NULL,
  `port` varchar(512) NULL DEFAULT NULL,
  `provider_id` int(11) NULL DEFAULT NULL,
  `providers` varchar(512) NULL DEFAULT NULL,
  `providers_streams` varchar(512) NULL DEFAULT NULL,
  `ssl` varchar(512) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_icon` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `channel_id` (`channel_id`),
  KEY `provider_id` (`provider_id`),
  KEY `stream_id` (`stream_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- providers_streams
CREATE TABLE IF NOT EXISTS `providers_streams` (
  `added` int(11) NULL DEFAULT NULL,
  `category_array` varchar(512) NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `channel_id` int(11) NULL DEFAULT NULL,
  `data` mediumtext NULL DEFAULT NULL,
  `hls` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ip` varchar(64) NULL DEFAULT NULL,
  `legacy` tinyint(1) NULL DEFAULT '0',
  `modified` varchar(512) NULL DEFAULT NULL,
  `name` varchar(255) NULL DEFAULT NULL,
  `password` varchar(255) NULL DEFAULT NULL,
  `port` varchar(512) NULL DEFAULT NULL,
  `provider_id` int(11) NULL DEFAULT NULL,
  `providers` varchar(512) NULL DEFAULT NULL,
  `providers_streams` varchar(512) NULL DEFAULT NULL,
  `ssl` varchar(512) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_icon` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `category_id` (`category_id`),
  KEY `channel_id` (`channel_id`),
  KEY `provider_id` (`provider_id`),
  KEY `stream_id` (`stream_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;
