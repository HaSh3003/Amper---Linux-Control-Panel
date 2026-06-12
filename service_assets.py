from __future__ import annotations

import glob
import subprocess
from dataclasses import dataclass
from pathlib import Path


@dataclass
class AssetLink:
    label: str
    path: str


@dataclass
class ServiceAssets:
    configs: list[AssetLink]
    logs: list[AssetLink]
    admin_url: str | None = None


CONFIG_CANDIDATES: dict[str, list[tuple[str, str]]] = {
    "apache": [
        ("apache2.conf", "/etc/apache2/apache2.conf"),
        ("httpd.conf", "/etc/httpd/conf/httpd.conf"),
        ("ports.conf", "/etc/apache2/ports.conf"),
        ("000-default.conf", "/etc/apache2/sites-available/000-default.conf"),
        ("default.conf", "/etc/httpd/conf.d/000-default.conf"),
    ],
    "nginx": [
        ("nginx.conf", "/etc/nginx/nginx.conf"),
        ("default site", "/etc/nginx/sites-available/default"),
    ],
    "mysql": [
        ("my.cnf", "/etc/mysql/my.cnf"),
        ("my.cnf", "/etc/my.cnf"),
        ("mysqld.cnf", "/etc/mysql/mysql.conf.d/mysqld.cnf"),
    ],
    "mariadb": [
        ("my.cnf", "/etc/mysql/my.cnf"),
        ("my.cnf", "/etc/my.cnf"),
        ("50-server.cnf", "/etc/mysql/mariadb.conf.d/50-server.cnf"),
    ],
    "postgresql": [
        ("postgresql.conf", "/etc/postgresql/*/main/postgresql.conf"),
        ("pg_hba.conf", "/etc/postgresql/*/main/pg_hba.conf"),
    ],
    "redis": [
        ("redis.conf", "/etc/redis/redis.conf"),
        ("redis.conf", "/etc/redis.conf"),
    ],
    "mongodb": [
        ("mongod.conf", "/etc/mongod.conf"),
        ("mongod.conf", "/etc/mongodb.conf"),
    ],
    "php": [
        ("php.ini (Apache)", "/etc/php/*/apache2/php.ini"),
        ("php.ini (FPM)", "/etc/php/*/fpm/php.ini"),
        ("php.ini (CLI)", "/etc/php/*/cli/php.ini"),
    ],
    "phpmyadmin": [
        ("config.inc.php", "/etc/phpmyadmin/config.inc.php"),
        ("config.inc.php", "/usr/share/phpmyadmin/config.inc.php"),
        ("apache.conf", "/etc/phpmyadmin/apache.conf"),
    ],
}

LOG_CANDIDATES: dict[str, list[tuple[str, str]]] = {
    "apache": [
        ("error.log", "/var/log/apache2/error.log"),
        ("access.log", "/var/log/apache2/access.log"),
        ("error_log", "/var/log/httpd/error_log"),
        ("access_log", "/var/log/httpd/access_log"),
    ],
    "nginx": [
        ("error.log", "/var/log/nginx/error.log"),
        ("access.log", "/var/log/nginx/access.log"),
    ],
    "mysql": [
        ("error.log", "/var/log/mysql/error.log"),
        ("mysql.log", "/var/log/mysqld.log"),
    ],
    "mariadb": [
        ("error.log", "/var/log/mysql/error.log"),
    ],
    "postgresql": [
        ("postgresql log dir", "/var/log/postgresql"),
    ],
    "redis": [
        ("redis log", "/var/log/redis/redis-server.log"),
    ],
    "mongodb": [
        ("mongod.log", "/var/log/mongodb/mongod.log"),
    ],
    "php": [
        ("PHP log", "/var/log/php*-fpm.log"),
        ("Apache PHP log", "/var/log/apache2/error.log"),
    ],
    "phpmyadmin": [
        ("Apache error.log", "/var/log/apache2/error.log"),
    ],
}

ADMIN_URLS: dict[str, list[str]] = {
    "apache": ["http://localhost", "http://127.0.0.1"],
    "nginx": ["http://localhost", "http://127.0.0.1"],
    "phpmyadmin": [
        "http://localhost/phpmyadmin",
        "http://127.0.0.1/phpmyadmin",
        "http://localhost/phpMyAdmin",
    ],
}

PHPMYADMIN_MARKERS = [
    "/etc/phpmyadmin/config.inc.php",
    "/usr/share/phpmyadmin/config.inc.php",
]


def _expand(pattern: str) -> list[str]:
    return sorted(glob.glob(pattern))


def _resolve_candidates(entries: list[tuple[str, str]]) -> list[AssetLink]:
    found: list[AssetLink] = []
    seen: set[str] = set()
    for label, pattern in entries:
        paths = [pattern] if "*" not in pattern else _expand(pattern)
        for path in paths:
            if path in seen:
                continue
            if Path(path).exists():
                seen.add(path)
                found.append(AssetLink(label=label, path=path))
    return found


def get_assets(service_key: str) -> ServiceAssets:
    configs = _resolve_candidates(CONFIG_CANDIDATES.get(service_key, []))
    logs = _resolve_candidates(LOG_CANDIDATES.get(service_key, []))
    admin_url = None
    for url in ADMIN_URLS.get(service_key, []):
        admin_url = url
        break
    return ServiceAssets(configs=configs, logs=logs, admin_url=admin_url)


def php_is_installed() -> bool:
    result = subprocess.run(
        ["php", "--version"],
        capture_output=True,
        text=True,
        check=False,
    )
    return result.returncode == 0


def phpmyadmin_is_installed() -> bool:
    for marker in PHPMYADMIN_MARKERS:
        if Path(marker).exists():
            return True
    return False


def open_path(path: str) -> bool:
    target = Path(path)
    if not target.exists():
        return False
    subprocess.Popen(
        ["xdg-open", str(target)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return True


def open_url(url: str) -> bool:
    subprocess.Popen(
        ["xdg-open", url],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return True
