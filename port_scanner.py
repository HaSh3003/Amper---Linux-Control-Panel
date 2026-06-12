from __future__ import annotations

from dataclasses import dataclass

import psutil

from service_manager import ServiceInfo

@dataclass
class PortEntry:
    port: int
    pid: int
    process_name: str
    address: str


@dataclass
class Conflict:
    port: int
    pid: int
    process_name: str
    service_key: str
    service_label: str
    reason: str


def _normalize_address(address) -> str:
    if address is None:
        return ""
    host = getattr(address, "host", None)
    if host is None:
        host = getattr(address, "ip", None)
    if host is not None:
        if host in ("", "0.0.0.0", "::", "::ffff:0.0.0.0"):
            return "0.0.0.0"
        return str(host)
    return str(address)


def _resolve_process_name(pid: int) -> str:
    if pid <= 0:
        return ""
    try:
        return psutil.Process(pid).name()
    except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
        return ""


def scan_listening_ports() -> list[PortEntry]:
    entries: list[PortEntry] = []
    seen: set[tuple[int, int, str]] = set()
    try:
        connections = psutil.net_connections(kind="inet")
    except (psutil.AccessDenied, PermissionError):
        return entries
    for conn in connections:
        if conn.status != psutil.CONN_LISTEN:
            continue
        if conn.laddr is None:
            continue
        port = conn.laddr.port
        address = _normalize_address(conn.laddr)
        pid = conn.pid or 0
        dedupe_key = (port, pid, address)
        if dedupe_key in seen:
            continue
        seen.add(dedupe_key)
        entries.append(
            PortEntry(
                port=port,
                pid=pid,
                process_name=_resolve_process_name(pid),
                address=address,
            )
        )
    entries.sort(key=lambda item: (item.port, item.pid))
    return entries


def get_ports_for_service(service: ServiceInfo, ports: list[PortEntry]) -> list[int]:
    if service.main_pid <= 0:
        return []
    matched = sorted(
        {
            entry.port
            for entry in ports
            if entry.pid == service.main_pid
        }
    )
    return matched


def detect_conflicts(services: list[ServiceInfo], ports: list[PortEntry]) -> list[Conflict]:
    conflicts: list[Conflict] = []
    port_map: dict[int, list[PortEntry]] = {}
    for entry in ports:
        port_map.setdefault(entry.port, []).append(entry)
    for service in services:
        for default_port in service.ports:
            listeners = port_map.get(default_port, [])
            if not listeners:
                continue
            for listener in listeners:
                if service.state == "active" and service.main_pid > 0:
                    if listener.pid == service.main_pid:
                        continue
                    conflicts.append(
                        Conflict(
                            port=default_port,
                            pid=listener.pid,
                            process_name=listener.process_name,
                            service_key=service.key,
                            service_label=service.label,
                            reason="port_bound_by_other",
                        )
                    )
                elif service.state != "active":
                    conflicts.append(
                        Conflict(
                            port=default_port,
                            pid=listener.pid,
                            process_name=listener.process_name,
                            service_key=service.key,
                            service_label=service.label,
                            reason="port_occupied_while_stopped",
                        )
                    )
    unique: dict[tuple[int, int, str], Conflict] = {}
    for conflict in conflicts:
        unique[(conflict.port, conflict.pid, conflict.service_key)] = conflict
    return sorted(unique.values(), key=lambda item: (item.port, item.service_key))


def conflict_port_set(conflicts: list[Conflict]) -> set[int]:
    return {conflict.port for conflict in conflicts}


def conflict_labels_for_port(port: int, conflicts: list[Conflict]) -> str:
    labels = sorted(
        {
            conflict.service_label
            for conflict in conflicts
            if conflict.port == port
        }
    )
    return ", ".join(labels)
