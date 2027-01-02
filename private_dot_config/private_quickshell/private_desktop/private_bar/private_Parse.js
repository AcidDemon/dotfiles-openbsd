.pragma library

function iconFor(percent, icons) {
    const step = Math.floor(100 / icons.length);
    return icons[Math.max(0, Math.min(icons.length - 1, Math.floor(percent / step)))];
}

function cpuSamples(stat) {
    return stat.split("\n").filter(line => /^cpu\d*\s/.test(line)).map(line => {
        const fields = line.trim().split(/\s+/);
        const times = fields.slice(1).map(Number);
        const [user, nice, system, idle, iowait = 0, irq = 0, softirq = 0, steal = 0] = times;
        return {
            name: fields[0],
            total: times.reduce((sum, value) => sum + value, 0),
            idle: idle + iowait,
            iowait,
            system: system + irq + softirq + steal,
            user: user + nice
        };
    });
}

// iowait counts as idle in `percent`; the parts are percent of the interval too (the kernel's iowait counter
// can step back, hence the floor)
function cpuUsage(previous, current) {
    return current.map(sample => {
        const before = previous.find(p => p.name === sample.name);
        const delta = key => before ? sample[key] - before[key] : 0;
        const total = delta("total");
        const part = key => total > 0 ? Math.max(0, 100 * delta(key) / total) : 0;
        return {
            name: sample.name,
            percent: total > 0 ? Math.round(100 * (total - delta("idle")) / total) : 0,
            iowait: part("iowait"),
            system: part("system"),
            user: part("user")
        };
    });
}

function memInfo(text, arcstats) {
    const kb = key => Number((text.match(new RegExp(`^${key}:\\s+(\\d+)`, "m")) || [])[1] || 0);
    const gib = value => value / 1048576;
    const total = kb("MemTotal");
    // waybar counts ZFS ARC as available
    const arc = Number(((arcstats || "").match(/^size\s+\d+\s+(\d+)/m) || [])[1] || 0) / 1024;
    const avail = kb("MemAvailable") + arc;
    const swapTotal = kb("SwapTotal");
    const swapUsed = swapTotal - kb("SwapFree");
    // apps (usedG) + ARC + cache + free = total
    return {
        totalG: gib(total),
        availG: gib(avail),
        usedG: gib(total - avail),
        arcG: gib(arc),
        cacheG: gib(Math.max(0, kb("MemAvailable") - kb("MemFree"))),
        freeG: gib(kb("MemFree")),
        swapTotalG: gib(swapTotal),
        pct: total ? Math.floor(100 * (total - avail) / total) : 0,
        swapUsedG: gib(swapUsed),
        swapPct: swapTotal ? Math.floor(100 * swapUsed / swapTotal) : 0
    };
}

function battery(uevent) {
    const value = key => {
        const match = uevent.match(new RegExp(`^POWER_SUPPLY_${key}=(.*)$`, "m"));
        return match ? match[1] : null;
    };
    const status = value("STATUS");
    if (status === null) return null;

    const now = Number(value("ENERGY_NOW") ?? value("CHARGE_NOW") ?? 0);
    const full = Number(value("ENERGY_FULL") ?? value("CHARGE_FULL") ?? 0);
    const rate = Math.abs(Number(value("POWER_NOW") ?? value("CURRENT_NOW") ?? 0));
    const raw = Number(value("CAPACITY") ?? (full ? 100 * now / full : 0));
    // µW, µWh, µAh and µV; a battery that counts charge gives Wh at its design voltage
    const volts = Number(value("VOLTAGE_MIN_DESIGN") ?? value("VOLTAGE_NOW") ?? 0) / 1e6;
    const wh = key => value(`ENERGY_${key}`) !== null ? Number(value(`ENERGY_${key}`)) / 1e6 : Number(value(`CHARGE_${key}`) ?? 0) / 1e6 * volts;
    const watts = value("POWER_NOW") !== null ? Math.abs(Number(value("POWER_NOW"))) / 1e6
        : Math.abs(Number(value("CURRENT_NOW") ?? 0)) * Number(value("VOLTAGE_NOW") ?? 0) / 1e12;
    // openbsd: no charge limit on this laptop, so no waybar full-at = 95 scaling
    const capacity = Math.min(100, Math.round(raw));

    // waybar shows a battery held at its charge limit as Plugged
    let timeTo = status === "Not charging" ? "Plugged" : status;
    if (rate > 0 && (status === "Charging" || status === "Discharging")) {
        const hours = (status === "Charging" ? full - now : now) / rate;
        const whole = Math.floor(hours);
        const label = status === "Charging" ? "Full in" : "Empty in";
        timeTo = `${label} ${whole} h ${Math.floor((hours - whole) * 60)} min`;
    }
    return { status, capacity, timeTo, watts, energyNow: wh("NOW"), energyFull: wh("FULL") };
}

function backlight(line) {
    const fields = line.trim().split(",");
    if (fields.length < 4) return null;
    return { device: fields[0], percent: parseInt(fields[3]) };
}

// /proc/net/dev: { interface: { rx, tx } } in bytes
function netDev(text) {
    const out = {};
    for (const line of text.split("\n")) {
        const match = line.match(/^\s*([^:\s]+):(.*)$/);
        if (!match) continue;
        const fields = match[2].trim().split(/\s+/).map(Number);
        out[match[1]] = { rx: fields[0], tx: fields[8] };
    }
    return out;
}

// B/s per interface; a counter that went back (the interface came again) reads 0
function netRates(before, after, seconds) {
    const out = {};
    for (const name in after) {
        const was = before[name];
        const rate = key => was && seconds > 0 ? Math.max(0, (after[name][key] - was[key]) / seconds) : 0;
        out[name] = { down: rate("rx"), up: rate("tx") };
    }
    return out;
}

// "nmcli -t -f GENERAL.DEVICE,GENERAL.TYPE,GENERAL.CONNECTION,CAPABILITIES.SPEED,IP4.*,IP6.* device show":
// { device: { type, connection, speed (Mb/s, 0 unknown), v4, v6 (not link-local), gateway, gateway6, dns,
// metric (of its IPv4 default route, null without one) } }
function nmDevices(text) {
    const out = {};
    const one = { "GENERAL.CONNECTION": "connection", "GENERAL.TYPE": "type", "IP4.GATEWAY": "gateway", "IP6.GATEWAY": "gateway6" };
    const many = { "IP4.ADDRESS": "v4", "IP4.DNS": "dns", "IP6.ADDRESS": "v6", "IP6.DNS": "dns" };
    let dev = null;
    for (const line of text.split("\n")) {
        const cut = line.indexOf(":");
        if (cut < 0) continue;
        const key = line.slice(0, cut).replace(/\[\d+\]$/, "");
        const value = line.slice(cut + 1).trim();
        const route = key === "IP4.ROUTE" && value.match(/^dst = 0\.0\.0\.0\/0,.*mt = (\d+)/);
        if (key === "GENERAL.DEVICE") dev = out[value] = { type: "", connection: "", speed: 0, v4: [], v6: [], gateway: "", gateway6: "", dns: [], metric: null };
        else if (!dev) continue;
        else if (one[key]) dev[one[key]] = value;
        else if (many[key] && !(key === "IP6.ADDRESS" && value.startsWith("fe80:"))) dev[many[key]].push(value);
        else if (key === "CAPABILITIES.SPEED") dev.speed = parseInt(value) || 0;
        else if (route) dev.metric = Math.min(dev.metric ?? Infinity, Number(route[1]));
    }
    return out;
}

// the wired and Wi-Fi links that are up, the one with the default route first; virtual links are no uplinks
function uplinks(devices) {
    return Object.keys(devices)
        .filter(name => (devices[name].type === "ethernet" || devices[name].type === "wifi") && devices[name].connection !== "")
        .sort((a, b) => (devices[a].metric ?? 1e9) - (devices[b].metric ?? 1e9));
}

// "nmcli -t -e no -f IN-USE,DEVICE,FREQ,SIGNAL,SSID device wifi list": the access point each device is on,
// { device: { ssid, signal (%), band } }
function wifiLinks(text) {
    const out = {};
    for (const line of text.split("\n")) {
        const fields = line.split(":");
        if (fields[0] !== "*" || fields.length < 5) continue;
        const mhz = parseInt(fields[2]) || 0;
        const band = mhz >= 5925 ? "6 GHz" : mhz >= 5000 ? "5 GHz" : mhz >= 2400 ? "2.4 GHz" : "";
        out[fields[1]] = { ssid: fields.slice(4).join(":"), signal: parseInt(fields[3]) || 0, band };
    }
    return out;
}

// what ifconfig.me answered, if it is an address
function publicIp(text) {
    const value = text.trim();
    return /^(\d{1,3}\.){3}\d{1,3}$/.test(value) || (/^[0-9a-f:]{2,39}$/i.test(value) && value.includes(":")) ? value : "";
}

// ponytail: parses the waybar scripts' Pango JSON, give them plain output when the waybar module goes
function plainText(markup) {
    return markup.replace(/<[^>]*>/g, "").replace(/^\S+\s*/, "").trim();
}

function temperature(output) {
    if (!output.trim()) return null;
    const data = JSON.parse(output);
    return { cls: data.class, tip: data.tooltip, value: parseInt(plainText(data.text)) };
}

// first active WireGuard or VPN connection in "nmcli -t -f NAME,TYPE connection show --active"
function nmTunnel(output) {
    for (const line of output.split("\n")) {
        const cut = line.lastIndexOf(":");
        if (cut < 0) continue;
        const type = line.slice(cut + 1);
        if (type === "wireguard" || type === "vpn") return line.slice(0, cut).replace(/\\:/g, ":");
    }
    return "";
}

// "ip -j -d addr show": the tunnels that are up, WireGuard links by name, then Tailscale;
// [{ dev, kind: wireguard | tailscale, v4, v6 }]. Up means an IPv4 address, as in waybar's vpn.sh.
function tunnels(json) {
    let links;
    try {
        links = JSON.parse(json);
    } catch (e) {
        return [];
    }
    const out = [];
    for (const link of links) {
        const wireguard = link.linkinfo?.info_kind === "wireguard";
        if (!wireguard && link.ifname !== "tailscale0") continue;
        const addrs = (link.addr_info ?? []).filter(a => a.scope !== "link");
        const of = family => addrs.filter(a => a.family === family).map(a => `${a.local}/${a.prefixlen}`);
        if (of("inet").length) out.push({ dev: link.ifname, kind: wireguard ? "wireguard" : "tailscale", v4: of("inet"), v6: of("inet6") });
    }
    return out.sort((a, b) => (a.kind === "tailscale") - (b.kind === "tailscale") || a.dev.localeCompare(b.dev));
}

// "tailscale status --json": the peers that moved traffic lately, most bytes first, and the rest as counts;
// expiry is the ms left on this node's key at `now`
function tailscale(json, now) {
    let s;
    try {
        s = JSON.parse(json);
    } catch (e) {
        return null;
    }
    const short = node => (node?.DNSName ?? "").split(".")[0] || node?.HostName || "";
    const peers = Object.values(s.Peer ?? {});
    return {
        state: s.BackendState ?? "",
        tailnet: s.CurrentTailnet?.Name || (s.MagicDNSSuffix ?? ""),
        name: short(s.Self),
        ip: (s.Self?.TailscaleIPs ?? []).find(ip => !ip.includes(":")) ?? "",
        exitNode: short(peers.find(p => p.ExitNode)),
        online: peers.filter(p => p.Online).length,
        total: peers.length,
        active: peers.filter(p => p.Active)
            .map(p => ({ name: short(p), direct: !!p.CurAddr, relay: p.Relay ?? "", rx: p.RxBytes ?? 0, tx: p.TxBytes ?? 0 }))
            .sort((a, b) => b.rx + b.tx - a.rx - a.tx),
        health: s.Health ?? [],
        expiry: s.Self?.KeyExpiry ? Date.parse(s.Self.KeyExpiry) - now : Infinity
    };
}

// openbsd: qs-net's key=value lines stand in for Quickshell.Networking; kind is "" when there is no uplink
function net(output) {
    const value = key => (output.match(new RegExp(`^${key}=(.*)$`, "m")) || [])[1] ?? "";
    return {
        kind: value("kind"),
        name: value("iface"),
        address: value("address"),
        wifiOn: value("wifi") === "up",
        ssid: value("ssid"),
        strength: parseInt(value("strength")) || 0
    };
}
