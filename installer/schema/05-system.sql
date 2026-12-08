-- ===========================================================================
--  05-system.sql  |  esquema generado por tools/gen_schema.py
-- ---------------------------------------------------------------------------
--  Tablas: blocked_asns, blocked_ips, blocked_isps, blocked_servers, blocked_uas, blocked_user_agents, certbot_ssl, crontab, detect_restream_logs, hmac_keys, iptables, login_logs, mysql_syslog, panel_logs, panel_settings, proxies, queue, rtmp_ips, servers, servers_stats, settings, signals, sysctl
--  Derivado del codigo PHP incluido en decoded/ (Apache-2.0).
--  NO editar a mano: regenerar con `python3 tools/gen_schema.py`.
--
--  Los tipos son deliberadamente permisivos (varchar/mediumtext) para aceptar
--  cualquier dato que el panel escriba. Los indices cubren las claves ajenas
--  mas usadas.
-- ===========================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- blocked_asns
CREATE TABLE IF NOT EXISTS `blocked_asns` (
  `asn` varchar(512) NULL DEFAULT NULL,
  `blocked` tinyint(1) NULL DEFAULT '0',
  `blocked_asns` tinyint(1) NULL DEFAULT '0',
  `country` varchar(512) NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `domain` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `isp` varchar(512) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `num_ips` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- blocked_ips
CREATE TABLE IF NOT EXISTS `blocked_ips` (
  `block_id` int(11) NULL DEFAULT NULL,
  `blocked_ips` tinyint(1) NULL DEFAULT '0',
  `date` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ip` varchar(64) NULL DEFAULT NULL,
  `mysql_syslog` varchar(512) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `block_id` (`block_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- blocked_isps
CREATE TABLE IF NOT EXISTS `blocked_isps` (
  `blocked_isps` tinyint(1) NULL DEFAULT '0',
  `date` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `isp` varchar(512) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- blocked_servers
CREATE TABLE IF NOT EXISTS `blocked_servers` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `date` int(11) NULL DEFAULT NULL,
  `ip` varchar(64) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- blocked_uas
CREATE TABLE IF NOT EXISTS `blocked_uas` (
  `attempts_blocked` varchar(512) NULL DEFAULT NULL,
  `blocked_uas` tinyint(1) NULL DEFAULT '0',
  `date` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `notes` mediumtext NULL DEFAULT NULL,
  `user_agent` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- blocked_user_agents
CREATE TABLE IF NOT EXISTS `blocked_user_agents` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `date` int(11) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `user_agent` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- certbot_ssl
CREATE TABLE IF NOT EXISTS `certbot_ssl` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `cert_path` varchar(512) NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `domain` varchar(512) NULL DEFAULT NULL,
  `key_path` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- crontab
CREATE TABLE IF NOT EXISTS `crontab` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `crontab` varchar(512) NULL DEFAULT NULL,
  `enabled` int(11) NULL DEFAULT NULL,
  `filename` varchar(1024) NULL DEFAULT NULL,
  `time` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- detect_restream_logs
CREATE TABLE IF NOT EXISTS `detect_restream_logs` (
  `detect_restream_logs` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ip` varchar(64) NULL DEFAULT NULL,
  `lines` varchar(512) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `time` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `user_id` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `stream_id` (`stream_id`),
  KEY `user_id` (`user_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- hmac_keys
CREATE TABLE IF NOT EXISTS `hmac_keys` (
  `date` int(11) NULL DEFAULT NULL,
  `enabled` int(11) NULL DEFAULT NULL,
  `hmac_keys` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `key` varchar(255) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- iptables
CREATE TABLE IF NOT EXISTS `iptables` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `database` mediumtext NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `error` mediumtext NULL DEFAULT NULL,
  `ip` varchar(64) NULL DEFAULT NULL,
  `mysql_syslog` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `server_id` (`server_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- login_logs
CREATE TABLE IF NOT EXISTS `login_logs` (
  `access_code` varchar(255) NULL DEFAULT NULL,
  `access_codes` varchar(512) NULL DEFAULT NULL,
  `code` varchar(255) NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `login_ip` varchar(64) NULL DEFAULT NULL,
  `login_logs` varchar(512) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `user_id` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  `users` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `code` (`code`),
  KEY `user_id` (`user_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- mysql_syslog
CREATE TABLE IF NOT EXISTS `mysql_syslog` (
  `block_id` int(11) NULL DEFAULT NULL,
  `blocked_ips` tinyint(1) NULL DEFAULT '0',
  `database` mediumtext NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `error` mediumtext NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ip` varchar(64) NULL DEFAULT NULL,
  `mysql_syslog` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `block_id` (`block_id`),
  KEY `server_id` (`server_id`),
  KEY `username` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- panel_logs
CREATE TABLE IF NOT EXISTS `panel_logs` (
  `date` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `line` varchar(512) NULL DEFAULT NULL,
  `log_extra` varchar(512) NULL DEFAULT NULL,
  `log_message` varchar(512) NULL DEFAULT NULL,
  `panel_logs` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `unique` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `server_id` (`server_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- panel_settings
CREATE TABLE IF NOT EXISTS `panel_settings` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `value` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `panel_settings_name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- proxies
CREATE TABLE IF NOT EXISTS `proxies` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `enabled` int(11) NULL DEFAULT NULL,
  `proxy_ip` varchar(512) NULL DEFAULT NULL,
  `proxy_pass` varchar(512) NULL DEFAULT NULL,
  `proxy_port` varchar(512) NULL DEFAULT NULL,
  `proxy_user` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- queue
CREATE TABLE IF NOT EXISTS `queue` (
  `added` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `pid` int(11) NULL DEFAULT NULL,
  `queue` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `server_id` (`server_id`),
  KEY `stream_id` (`stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- rtmp_ips
CREATE TABLE IF NOT EXISTS `rtmp_ips` (
  `date` int(11) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ip` varchar(64) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `password` varchar(255) NULL DEFAULT NULL,
  `pull` varchar(512) NULL DEFAULT NULL,
  `push` varchar(512) NULL DEFAULT NULL,
  `rtmp_ips` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- servers
CREATE TABLE IF NOT EXISTS `servers` (
  `activity_id` int(11) NULL DEFAULT NULL,
  `adaptive_link` varchar(512) NULL DEFAULT NULL,
  `audio_codec` varchar(512) NULL DEFAULT NULL,
  `audio_devices` varchar(512) NULL DEFAULT NULL,
  `bitrate` int(11) NULL DEFAULT NULL,
  `bytes_received` varchar(512) NULL DEFAULT NULL,
  `bytes_sent` varchar(512) NULL DEFAULT NULL,
  `category_id` int(11) NULL DEFAULT NULL,
  `cc_info` varchar(512) NULL DEFAULT NULL,
  `cchannel_rsources` varchar(512) NULL DEFAULT NULL,
  `certbot_ssl` varchar(512) NULL DEFAULT NULL,
  `channel_id` int(11) NULL DEFAULT NULL,
  `clients` varchar(512) NULL DEFAULT NULL,
  `connections` int(11) NULL DEFAULT NULL,
  `container` varchar(255) NULL DEFAULT NULL,
  `cpu` int(11) NULL DEFAULT NULL,
  `current_source` varchar(512) NULL DEFAULT NULL,
  `date` int(11) NULL DEFAULT NULL,
  `date_end` int(11) NULL DEFAULT NULL,
  `date_start` int(11) NULL DEFAULT NULL,
  `dateadded` int(11) NULL DEFAULT NULL,
  `device_id` int(11) NULL DEFAULT NULL,
  `direct_proxy` varchar(512) NULL DEFAULT NULL,
  `direct_source` varchar(1024) NULL DEFAULT NULL,
  `divergence` int(11) NULL DEFAULT NULL,
  `domain_name` varchar(1024) NULL DEFAULT NULL,
  `enable_proxy` tinyint(1) NULL DEFAULT '0',
  `enabled` int(11) NULL DEFAULT NULL,
  `enigma2_devices` varchar(512) NULL DEFAULT NULL,
  `epg_id` int(11) NULL DEFAULT NULL,
  `error` mediumtext NULL DEFAULT NULL,
  `errors` varchar(512) NULL DEFAULT NULL,
  `filename` varchar(1024) NULL DEFAULT NULL,
  `fps` varchar(512) NULL DEFAULT NULL,
  `geoip_country_code` varchar(512) NULL DEFAULT NULL,
  `governor` varchar(512) NULL DEFAULT NULL,
  `governors` varchar(512) NULL DEFAULT NULL,
  `gpu_info` varchar(512) NULL DEFAULT NULL,
  `hls_end` varchar(512) NULL DEFAULT NULL,
  `hmac_id` int(11) NULL DEFAULT NULL,
  `hmac_identifier` varchar(512) NULL DEFAULT NULL,
  `http_broadcast_port` varchar(512) NULL DEFAULT NULL,
  `https_broadcast_port` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `interfaces` varchar(512) NULL DEFAULT NULL,
  `iostat_info` varchar(512) NULL DEFAULT NULL,
  `ip` varchar(64) NULL DEFAULT NULL,
  `is_e2` tinyint(1) NULL DEFAULT '0',
  `is_mag` tinyint(1) NULL DEFAULT '0',
  `is_main` tinyint(1) NULL DEFAULT '0',
  `is_restreamer` tinyint(1) NULL DEFAULT '0',
  `isp` varchar(512) NULL DEFAULT NULL,
  `last_check_ago` int(11) NULL DEFAULT NULL,
  `last_status` int(11) NULL DEFAULT NULL,
  `lines` varchar(512) NULL DEFAULT NULL,
  `lines_activity` varchar(512) NULL DEFAULT NULL,
  `lines_live` varchar(512) NULL DEFAULT NULL,
  `llod` varchar(512) NULL DEFAULT NULL,
  `log_extra` varchar(512) NULL DEFAULT NULL,
  `log_message` varchar(512) NULL DEFAULT NULL,
  `mac` varchar(32) NULL DEFAULT NULL,
  `mag_devices` varchar(512) NULL DEFAULT NULL,
  `mag_id` int(11) NULL DEFAULT NULL,
  `monitor_pid` varchar(512) NULL DEFAULT NULL,
  `movie_properties` varchar(512) NULL DEFAULT NULL,
  `mysql_syslog` varchar(512) NULL DEFAULT NULL,
  `network_interface` varchar(512) NULL DEFAULT NULL,
  `notes` mediumtext NULL DEFAULT NULL,
  `on_demand` varchar(512) NULL DEFAULT NULL,
  `ondemand_check` varchar(512) NULL DEFAULT NULL,
  `ondemand_date` int(11) NULL DEFAULT NULL,
  `ondemand_status` varchar(512) NULL DEFAULT NULL,
  `panel_logs` varchar(512) NULL DEFAULT NULL,
  `parent_id` int(11) NULL DEFAULT NULL,
  `php_pids` varchar(512) NULL DEFAULT NULL,
  `pid` int(11) NULL DEFAULT NULL,
  `ping` varchar(512) NULL DEFAULT NULL,
  `private_ip` varchar(64) NULL DEFAULT NULL,
  `progress_info` varchar(512) NULL DEFAULT NULL,
  `proxy_id` int(11) NULL DEFAULT NULL,
  `queue` varchar(512) NULL DEFAULT NULL,
  `remote_status` varchar(512) NULL DEFAULT NULL,
  `requests_per_second` varchar(512) NULL DEFAULT NULL,
  `resolution` varchar(512) NULL DEFAULT NULL,
  `response` varchar(512) NULL DEFAULT NULL,
  `season_num` varchar(512) NULL DEFAULT NULL,
  `seasons` varchar(512) NULL DEFAULT NULL,
  `series_id` int(11) NULL DEFAULT NULL,
  `series_no` varchar(512) NULL DEFAULT NULL,
  `server_hardware` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_ip` varchar(512) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `server_type` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `servers_stats` varchar(512) NULL DEFAULT NULL,
  `sid` varchar(512) NULL DEFAULT NULL,
  `source` varchar(1024) NULL DEFAULT NULL,
  `status` int(11) NULL DEFAULT NULL,
  `stream_display_name` varchar(512) NULL DEFAULT NULL,
  `stream_icon` varchar(512) NULL DEFAULT NULL,
  `stream_id` int(11) NULL DEFAULT NULL,
  `stream_info` varchar(512) NULL DEFAULT NULL,
  `stream_source` varchar(1024) NULL DEFAULT NULL,
  `stream_started` varchar(512) NULL DEFAULT NULL,
  `stream_status` varchar(512) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `streams_episodes` varchar(512) NULL DEFAULT NULL,
  `streams_errors` varchar(512) NULL DEFAULT NULL,
  `streams_series` varchar(512) NULL DEFAULT NULL,
  `streams_servers` varchar(512) NULL DEFAULT NULL,
  `sysctl` varchar(512) NULL DEFAULT NULL,
  `target_container` varchar(512) NULL DEFAULT NULL,
  `time` int(11) NULL DEFAULT NULL,
  `time_offset` int(11) NULL DEFAULT NULL,
  `title` varchar(255) NULL DEFAULT NULL,
  `title_sync` varchar(512) NULL DEFAULT NULL,
  `to_analyze` varchar(512) NULL DEFAULT NULL,
  `total_mem_used_percent` varchar(512) NULL DEFAULT NULL,
  `total_services` varchar(512) NULL DEFAULT NULL,
  `total_users` varchar(512) NULL DEFAULT NULL,
  `tv_archive_duration` int(11) NULL DEFAULT NULL,
  `tv_archive_server_id` int(11) NULL DEFAULT NULL,
  `type` int(11) NULL DEFAULT NULL,
  `user_agent` varchar(512) NULL DEFAULT NULL,
  `user_id` int(11) NULL DEFAULT NULL,
  `user_ip` varchar(64) NULL DEFAULT NULL,
  `username` varchar(255) NULL DEFAULT NULL,
  `users` varchar(512) NULL DEFAULT NULL,
  `uuid` varchar(255) NULL DEFAULT NULL,
  `video_codec` varchar(512) NULL DEFAULT NULL,
  `video_devices` varchar(512) NULL DEFAULT NULL,
  `watch_logs` varchar(512) NULL DEFAULT NULL,
  `watchdog_data` mediumtext NULL DEFAULT NULL,
  `whitelist_ips` mediumtext NULL DEFAULT NULL,
  `xui_revision` varchar(512) NULL DEFAULT NULL,
  `xui_version` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `activity_id` (`activity_id`),
  KEY `category_id` (`category_id`),
  KEY `channel_id` (`channel_id`),
  KEY `device_id` (`device_id`),
  KEY `epg_id` (`epg_id`),
  KEY `hmac_id` (`hmac_id`),
  KEY `mac` (`mac`),
  KEY `mag_id` (`mag_id`),
  KEY `parent_id` (`parent_id`),
  KEY `proxy_id` (`proxy_id`),
  KEY `series_id` (`series_id`),
  KEY `server_id` (`server_id`),
  KEY `stream_id` (`stream_id`),
  KEY `tv_archive_server_id` (`tv_archive_server_id`),
  KEY `user_id` (`user_id`),
  KEY `username` (`username`),
  KEY `uuid` (`uuid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- servers_stats
CREATE TABLE IF NOT EXISTS `servers_stats` (
  `bytes_received` varchar(512) NULL DEFAULT NULL,
  `bytes_received_total` varchar(512) NULL DEFAULT NULL,
  `bytes_sent` varchar(512) NULL DEFAULT NULL,
  `bytes_sent_total` varchar(512) NULL DEFAULT NULL,
  `connections` int(11) NULL DEFAULT NULL,
  `cpu` int(11) NULL DEFAULT NULL,
  `cpu_avg` varchar(512) NULL DEFAULT NULL,
  `cpu_cores` varchar(512) NULL DEFAULT NULL,
  `cpu_load_average` varchar(512) NULL DEFAULT NULL,
  `gpu_info` varchar(512) NULL DEFAULT NULL,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `iostat_info` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `server_type` varchar(512) NULL DEFAULT NULL,
  `servers` varchar(512) NULL DEFAULT NULL,
  `servers_stats` varchar(512) NULL DEFAULT NULL,
  `streams` varchar(512) NULL DEFAULT NULL,
  `time` int(11) NULL DEFAULT NULL,
  `total_disk_space` varchar(512) NULL DEFAULT NULL,
  `total_mem` varchar(512) NULL DEFAULT NULL,
  `total_mem_free` varchar(512) NULL DEFAULT NULL,
  `total_mem_used` varchar(512) NULL DEFAULT NULL,
  `total_mem_used_percent` varchar(512) NULL DEFAULT NULL,
  `total_running_streams` varchar(512) NULL DEFAULT NULL,
  `total_users` varchar(512) NULL DEFAULT NULL,
  `uptime` int(11) NULL DEFAULT NULL,
  `users` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `server_id` (`server_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- settings
CREATE TABLE IF NOT EXISTS `settings` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `allowed_stb_types` mediumtext NULL DEFAULT NULL,
  `alternative_titles` varchar(512) NULL DEFAULT NULL,
  `backups_pid` varchar(512) NULL DEFAULT NULL,
  `cache_changes` varchar(512) NULL DEFAULT NULL,
  `cache_thread_count` varchar(512) NULL DEFAULT NULL,
  `cc_time` int(11) NULL DEFAULT NULL,
  `enable_cache` tinyint(1) NULL DEFAULT '0',
  `fallback_parser` varchar(512) NULL DEFAULT NULL,
  `last_backup` int(11) NULL DEFAULT NULL,
  `last_cache` int(11) NULL DEFAULT NULL,
  `last_cache_taken` int(11) NULL DEFAULT NULL,
  `license` varchar(512) NULL DEFAULT NULL,
  `mag_default_type` varchar(512) NULL DEFAULT NULL,
  `mag_message` varchar(512) NULL DEFAULT NULL,
  `max_genres` varchar(512) NULL DEFAULT NULL,
  `max_items` varchar(512) NULL DEFAULT NULL,
  `percentage_match` varchar(512) NULL DEFAULT NULL,
  `redis_handler` varchar(512) NULL DEFAULT NULL,
  `redis_password` varchar(512) NULL DEFAULT NULL,
  `reissues` varchar(512) NULL DEFAULT NULL,
  `request_prebuffer` varchar(512) NULL DEFAULT NULL,
  `scan_seconds` int(11) NULL DEFAULT NULL,
  `security_key` varchar(512) NULL DEFAULT NULL,
  `server_name` varchar(512) NULL DEFAULT NULL,
  `settings` varchar(512) NULL DEFAULT NULL,
  `stalker_theme` varchar(512) NULL DEFAULT NULL,
  `status_uuid` varchar(512) NULL DEFAULT NULL,
  `thread_count` varchar(512) NULL DEFAULT NULL,
  `thread_count_movie` varchar(512) NULL DEFAULT NULL,
  `thread_count_show` varchar(512) NULL DEFAULT NULL,
  `total_users` varchar(512) NULL DEFAULT NULL,
  `update_data` int(11) NULL DEFAULT NULL,
    `timezone` varchar(64) NULL DEFAULT 'UTC',
  `default_timezone` varchar(64) NULL DEFAULT 'UTC',
  `recaptcha_v2_site_key` varchar(255) NULL DEFAULT NULL,
  `recaptcha_v2_secret_key` varchar(255) NULL DEFAULT NULL,
PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- signals
CREATE TABLE IF NOT EXISTS `signals` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `cache` varchar(512) NULL DEFAULT NULL,
  `custom_data` mediumtext NULL DEFAULT NULL,
  `pid` int(11) NULL DEFAULT NULL,
  `rtmp` varchar(512) NULL DEFAULT NULL,
  `server_id` int(11) NULL DEFAULT NULL,
  `signal_id` int(11) NULL DEFAULT NULL,
  `signals` varchar(512) NULL DEFAULT NULL,
  `time` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `server_id` (`server_id`),
  KEY `signal_id` (`signal_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- sysctl
CREATE TABLE IF NOT EXISTS `sysctl` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NULL DEFAULT NULL,
  `value` varchar(512) NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;
