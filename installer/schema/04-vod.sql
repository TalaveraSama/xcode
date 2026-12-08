-- ===========================================================================
--  04-vod.sql  |  esquema generado por tools/gen_schema.py
-- ---------------------------------------------------------------------------
--  Tablas: epg, epg_api, epg_channels, epg_data, epg_languages, ondemand_check, recordings, streams_arguments, streams_episodes, streams_series, watch_categories, watch_folders, watch_logs, watch_refresh
--  Derivado del codigo PHP incluido en decoded/ (Apache-2.0).
--  NO editar a mano: regenerar con `python3 tools/gen_schema.py`.
--
--  Los tipos son deliberadamente permisivos (varchar/mediumtext) para aceptar
--  cualquier dato que el panel escriba. Los indices cubren las claves ajenas
--  mas usadas.
-- ===========================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- epg
CREATE TABLE IF NOT EXISTS `epg` (
  `channel_id` int(11) NULL DEFAULT NULL,
  `data` mediumtext NULL DEFAULT NULL,
  `epg` varchar(512) NULL DEFAULT NULL,
  `epg_channels` varchar(512) NULL DEFAULT NULL,
  `epg_id` int(11) NULL DEFAULT NULL,
  `epg_name` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `langs` varchar(512) NULL DEFAULT NULL,
  `last_updated` int(11) NULL DEFAULT NULL,
  `name` varchar(255) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `channel_id` (`channel_id`),
  KEY `epg_id` (`epg_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- epg_api
CREATE TABLE IF NOT EXISTS `epg_api` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `affiliatecallsign` varchar(512) NULL DEFAULT NULL,
  `affiliateid` varchar(512) NULL DEFAULT NULL,
  `bcastlangs` varchar(512) NULL DEFAULT NULL,
  `callsign` varchar(512) NULL DEFAULT NULL,
  `eng` varchar(512) NULL DEFAULT NULL,
  `epg_api` varchar(512) NULL DEFAULT NULL,
  `name` varchar(255) NULL DEFAULT NULL,
  `picon` varchar(512) NULL DEFAULT NULL,
  `signaltype` varchar(512) NULL DEFAULT NULL,
  `stationid` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `videotype` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- epg_channels
CREATE TABLE IF NOT EXISTS `epg_channels` (
  `channel_id` int(11) NULL DEFAULT NULL,
  `epg` varchar(512) NULL DEFAULT NULL,
  `epg_channels` varchar(512) NULL DEFAULT NULL,
  `epg_id` int(11) NULL DEFAULT NULL,
  `epg_name` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `langs` varchar(512) NULL DEFAULT NULL,
  `name` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `channel_id` (`channel_id`),
  KEY `epg_id` (`epg_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- epg_data
CREATE TABLE IF NOT EXISTS `epg_data` (
  `channel_id` int(11) NULL DEFAULT NULL,
  `description` mediumtext NULL DEFAULT NULL,
  `epg_data` mediumtext NULL DEFAULT NULL,
  `epg_id` int(11) NULL DEFAULT NULL,
  `epg_lang` varchar(512) NULL DEFAULT NULL,
  `epg_offset` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `lang` varchar(255) NULL DEFAULT NULL,
  `listing_id` int(11) NULL DEFAULT NULL,
  `start` varchar(512) NULL DEFAULT NULL,
  `start_timestamp` int(11) NULL DEFAULT NULL,
  `stop_timestamp` int(11) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `title` varchar(255) NULL DEFAULT NULL,
  `tv_archive_duration` int(11) NULL DEFAULT NULL,
  `tv_archive_server_id` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `channel_id` (`channel_id`),
  KEY `epg_id` (`epg_id`),
  KEY `listing_id` (`listing_id`),
  KEY `tv_archive_server_id` (`tv_archive_server_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- epg_languages
CREATE TABLE IF NOT EXISTS `epg_languages` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `epg_languages` varchar(512) NULL DEFAULT NULL,
  `language` varchar(255) NULL DEFAULT NULL,
  `name` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ondemand_check
CREATE TABLE IF NOT EXISTS `ondemand_check` (
  `audio_codec` varchar(512) NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `direct_source` varchar(1024) NULL DEFAULT NULL,
  `errors` varchar(512) NULL DEFAULT NULL,
  `fps` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `llod` varchar(512) NULL DEFAULT NULL,
  `on_demand` varchar(512) NULL DEFAULT NULL,
  `ondemand_check` varchar(512) NULL DEFAULT NULL,
  `ondemand_date` int(11) NULL DEFAULT NULL,
  `ondemand_status` varchar(512) NULL DEFAULT NULL,
  `parent_id` int(11) NULL DEFAULT NULL,
  `pid` int(11) NULL DEFAULT NULL,
  `resolution` varchar(512) NULL DEFAULT NULL,
  `response` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `source_id` int(11) NULL DEFAULT NULL,
  `source_url` varchar(1024) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_icon` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `stream_source` varchar(1024) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `streams_servers` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `video_codec` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `category_id` (`category_id`),
  KEY `parent_id` (`parent_id`),
  KEY `server_id` (`server_id`),
  KEY `source_id` (`source_id`),
  KEY `stream_id` (`stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- recordings
CREATE TABLE IF NOT EXISTS `recordings` (
  `archive` varchar(512) NULL DEFAULT NULL,
  `created_id` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `recordings` varchar(512) NULL DEFAULT NULL,
  `source_id` int(11) NULL DEFAULT NULL,
  `start` varchar(512) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `created_id` (`created_id`),
  KEY `source_id` (`source_id`),
  KEY `stream_id` (`stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- streams_arguments
CREATE TABLE IF NOT EXISTS `streams_arguments` (
  `argument_default_value` varchar(512) NULL DEFAULT NULL,
  `argument_key` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `streams_arguments` mediumtext NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- streams_episodes
CREATE TABLE IF NOT EXISTS `streams_episodes` (
  `added` int(11) NULL DEFAULT NULL,
  `bitrate` int(11) NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `clients` varchar(512) NULL DEFAULT NULL,
  `compatible` varchar(512) NULL DEFAULT NULL,
  `cover` varchar(512) NULL DEFAULT NULL,
  `current_source` varchar(512) NULL DEFAULT NULL,
  `direct_proxy` varchar(512) NULL DEFAULT NULL,
  `direct_source` varchar(1024) NULL DEFAULT NULL,
  `episode_count` varchar(512) NULL DEFAULT NULL,
  `episode_num` varchar(512) NULL DEFAULT NULL,
  `episodes` varchar(512) NULL DEFAULT NULL,
  `hls_end` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `last_modified` int(11) NULL DEFAULT NULL,
  `last_modified_stream` int(11) NULL DEFAULT NULL,
  `latest_season` varchar(512) NULL DEFAULT NULL,
  `lines_live` varchar(512) NULL DEFAULT NULL,
  `monitor_pid` varchar(512) NULL DEFAULT NULL,
  `movie_properties` varchar(512) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `on_demand` varchar(512) NULL DEFAULT NULL,
  `parent_id` int(11) NULL DEFAULT NULL,
  `pid` int(11) NULL DEFAULT NULL,
  `plex_uuid` varchar(512) NULL DEFAULT NULL,
  `progress_info` varchar(512) NULL DEFAULT NULL,
  `rating` varchar(512) NULL DEFAULT NULL,
  `release_date` int(11) NULL DEFAULT NULL,
  `season_num` varchar(512) NULL DEFAULT NULL,
  `seasons` varchar(512) NULL DEFAULT NULL,
  `series_id` int(11) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `sid` varchar(512) NULL DEFAULT NULL,
  `source` varchar(1024) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `stream_info` varchar(512) NULL DEFAULT NULL,
  `stream_source` varchar(1024) NULL DEFAULT NULL,
  `stream_started` varchar(512) NULL DEFAULT NULL,
  `stream_status` varchar(512) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `streams_episodes` varchar(512) NULL DEFAULT NULL,
  `streams_series` varchar(512) NULL DEFAULT NULL,
  `streams_servers` varchar(512) NULL DEFAULT NULL,
  `target_container` varchar(512) NULL DEFAULT NULL,
  `title` varchar(255) NULL DEFAULT NULL,
  `tmdb_id` int(11) NULL DEFAULT NULL,
  `to_analyze` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `category_id` (`category_id`),
  KEY `parent_id` (`parent_id`),
  KEY `series_id` (`series_id`),
  KEY `server_id` (`server_id`),
  KEY `stream_id` (`stream_id`),
  KEY `tmdb_id` (`tmdb_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- streams_series
CREATE TABLE IF NOT EXISTS `streams_series` (
  `added` int(11) NULL DEFAULT NULL,
  `backdrop_path` varchar(512) NULL DEFAULT NULL,
  `bitrate` int(11) NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `clients` varchar(512) NULL DEFAULT NULL,
  `cover` varchar(512) NULL DEFAULT NULL,
  `cover_big` varchar(512) NULL DEFAULT NULL,
  `current_source` varchar(512) NULL DEFAULT NULL,
  `direct_proxy` varchar(512) NULL DEFAULT NULL,
  `direct_source` varchar(1024) NULL DEFAULT NULL,
  `episode_count` varchar(512) NULL DEFAULT NULL,
  `episode_num` varchar(512) NULL DEFAULT NULL,
  `hls_end` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `last_modified` int(11) NULL DEFAULT NULL,
  `last_modified_stream` int(11) NULL DEFAULT NULL,
  `latest_season` varchar(512) NULL DEFAULT NULL,
  `lines_live` varchar(512) NULL DEFAULT NULL,
  `monitor_pid` varchar(512) NULL DEFAULT NULL,
  `movie_properties` varchar(512) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `on_demand` varchar(512) NULL DEFAULT NULL,
  `parent_id` int(11) NULL DEFAULT NULL,
  `pid` int(11) NULL DEFAULT NULL,
  `plex_uuid` varchar(512) NULL DEFAULT NULL,
  `progress_info` varchar(512) NULL DEFAULT NULL,
  `rating` varchar(512) NULL DEFAULT NULL,
  `release_date` int(11) NULL DEFAULT NULL,
  `season_num` varchar(512) NULL DEFAULT NULL,
  `seasons` varchar(512) NULL DEFAULT NULL,
  `series_id` int(11) NULL DEFAULT NULL,
  `series_no` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `sid` varchar(512) NULL DEFAULT NULL,
  `similar` varchar(512) NULL DEFAULT NULL,
  `source` varchar(1024) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `stream_info` varchar(512) NULL DEFAULT NULL,
  `stream_source` varchar(1024) NULL DEFAULT NULL,
  `stream_started` varchar(512) NULL DEFAULT NULL,
  `stream_status` varchar(512) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `streams_episodes` varchar(512) NULL DEFAULT NULL,
  `streams_series` varchar(512) NULL DEFAULT NULL,
  `streams_servers` varchar(512) NULL DEFAULT NULL,
  `target_container` varchar(512) NULL DEFAULT NULL,
  `title` varchar(255) NULL DEFAULT NULL,
  `tmdb_id` int(11) NULL DEFAULT NULL,
  `tmdb_language` varchar(512) NULL DEFAULT NULL,
  `to_analyze` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `category_id` (`category_id`),
  KEY `parent_id` (`parent_id`),
  KEY `series_id` (`series_id`),
  KEY `server_id` (`server_id`),
  KEY `stream_id` (`stream_id`),
  KEY `tmdb_id` (`tmdb_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- watch_categories
CREATE TABLE IF NOT EXISTS `watch_categories` (
  `bouquets` mediumtext NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `genre` varchar(255) NULL DEFAULT NULL,
  `genre_id` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `type` int(11) NULL DEFAULT NULL,
  `watch_categories` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `category_id` (`category_id`),
  KEY `genre_id` (`genre_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- watch_folders
CREATE TABLE IF NOT EXISTS `watch_folders` (
  `active` varchar(512) NULL DEFAULT NULL,
  `bouquets` mediumtext NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `directory` varchar(512) NULL DEFAULT NULL,
  `fb_bouquets` mediumtext NULL DEFAULT NULL,
  `fb_category_id` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `last_run` int(11) NULL DEFAULT NULL,
  `plex_ip` varchar(512) NULL DEFAULT NULL,
  `plex_token` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `transcode_profile_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `watch_folders` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `category_id` (`category_id`),
  KEY `fb_category_id` (`fb_category_id`),
  KEY `server_id` (`server_id`),
  KEY `transcode_profile_id` (`transcode_profile_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- watch_logs
CREATE TABLE IF NOT EXISTS `watch_logs` (
  `dateadded` int(11) NULL DEFAULT NULL,
  `filename` varchar(1024) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `watch_logs` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `server_id` (`server_id`),
  KEY `stream_id` (`stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- watch_refresh
CREATE TABLE IF NOT EXISTS `watch_refresh` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `status` int(11) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `watch_refresh` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `stream_id` (`stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;
