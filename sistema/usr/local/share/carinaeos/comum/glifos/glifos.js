// CarinaeOS — os nossos ícones de traço (24×24), desenhados para o CarinaeOS: um quadrado de cor com o
// símbolo em branco (Configurações, menu da área de trabalho…). Usados por Glifo.qml e IconeQuadrado.qml.
.pragma library

var P = {
    wifi: "M2 8.5a15 15 0 0 1 20 0M5 12a10 10 0 0 1 14 0M8.5 15.5a5 5 0 0 1 7 0M12 19h.01",
    rede: "M9 3h6v5H9zM12 8v4M5 12h14M5 12v4M19 12v4M3 16h4v5H3zM17 16h4v5h-4z",
    bluetooth: "M7 7l10 10-5 4V3l5 4L7 17",
    ecras: "M3 4h18v12H3zM8 20h8M12 16v4",
    som: "M4 9v6h4l5 4V5L8 9zM16.5 8.5a5 5 0 0 1 0 7M19 6a8.5 8.5 0 0 1 0 12",
    energia: "M3 7h15v10H3zM21 10v4M11.5 8.5L9 12h3.5L10 15.5",
    aparencia: "M12 3a9 9 0 1 0 0 18c1.2 0 1.8-.8 1.8-1.7 0-1.3-1-1.6-1-2.8 0-1 .8-1.7 1.9-1.7H17a4 4 0 0 0 4-4C21 6.6 17 3 12 3zM7.5 11.5h.01M10 7.5h.01M14.5 7.5h.01",
    dock: "M5 4h14v8H5zM3 15h18v5H3zM7 17.5h.01M10.5 17.5h.01M14 17.5h.01M17.5 17.5h.01",
    janelas: "M3 4h8v7H3zM13 4h8v7h-8zM3 13h8v7H3zM13 13h8v7h-8z",
    notificacoes: "M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 20.5a2 2 0 0 0 4 0",
    pesquisa: "M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13zM15.5 15.5L21 21",
    aplicativos: "M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z",
    firewall: "M12 3l8 3v6c0 4.5-3.4 8-8 9-4.6-1-8-4.5-8-9V6zM9 12l2 2 4-4",
    cadeado: "M6 11h12v10H6zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11M12 15v2",
    privacidade: "M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12zM12 9.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5z",
    partilha: "M18 3.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5zM6 9.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5zM18 15.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5zM8.2 10.8l7.6-4.1M8.2 13.2l7.6 4.1",
    terminal: "M3 5h18v14H3zM7 10l3 2-3 2M12.5 15H16",
    teclado: "M2.5 6h19v12h-19zM6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14.5h10",
    rato: "M12 3a6 6 0 0 0-6 6v6a6 6 0 0 0 12 0V9a6 6 0 0 0-6-6zM12 7v3",
    impressoras: "M7 8V3h10v5M7 16H4V8h16v8h-3M7 13h10v8H7z",
    calendarios: "M4 5h16v16H4zM4 10h16M8 3v4M16 3v4",
    clipboard: "M9 3.5h6v3H9zM7 5H5v16h14V5h-2M8.5 12h7M8.5 16h5",
    contas: "M7 18h10a4 4 0 0 0 .5-8A5.5 5.5 0 0 0 6.9 8.5 4.5 4.5 0 0 0 7 18z",
    utilizadores: "M12 4a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM4 21a8 8 0 0 1 16 0",
    entrada: "M14 3h6v18h-6M3 12h11M10 8l4 4-4 4",
    regiao: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM3 12h18M12 3c2.5 2.7 3.8 5.7 3.8 9s-1.3 6.3-3.8 9M12 3c-2.5 2.7-3.8 5.7-3.8 9s1.3 6.3 3.8 9",
    datahora: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7v5l3.5 2",
    acessibilidade: "M12 3.5a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 0 0 0-3.6zM5 9l7 1.5L19 9M12 10.5V15M9 21l3-6 3 6",
    celular: "M7 2.5h10v19H7zM11 18.5h2",
    drivers: "M7 7h10v10H7zM10 10h4v4h-4zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4",
    jogos: "M7 9h10a4 4 0 0 1 4 4v1a3 3 0 0 1-5.4 1.8L14.5 14h-5l-1.1 1.8A3 3 0 0 1 3 14v-1a4 4 0 0 1 4-4zM7.5 11v3M6 12.5h3M15.5 12h.01M17.5 13.5h.01",
    windows: "M4 5.5l7-1v7H4zM13 4.2l7-1.2v8.5h-7zM4 13.5h7v7l-7-1zM13 13.5h7V21l-7-1.2z",
    sistema: "M12 4.5c2 2.5 2 6.5 0 9.5-2-3-2-7 0-9.5zM12 14c-2.6-.2-5.6-1.9-7-5.2 3.1.2 5.7 1.9 7 5.2zM12 14c2.6-.2 5.6-1.9 7-5.2-3.1.2-5.7 1.9-7 5.2zM5 18h14",
    orbita: "M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM3 12c0-2 4-4 9-4s9 2 9 4-4 4-9 4-9-2-9-4z",
    atualizacoes: "M20 4v5h-5M4 20v-5h5M19 9a7.5 7.5 0 0 0-13.6-1.5M5 15a7.5 7.5 0 0 0 13.6 1.5",
    casa: "M4 11l8-7 8 7M6 9.5V20h12V9.5M10 20v-5h4v5",
    etiquetas: "M3 12V4h8l10 10-8 8zM7.5 8h.01",
    boasvindas: "M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM18.5 16l.8 2 2 .8-2 .8-.8 2-.8-2-2-.8 2-.8z",
    manual: "M5 5a2 2 0 0 1 2-2h12v15H7a2 2 0 0 0-2 2zM5 20a2 2 0 0 0 2 2h12v-4",
    papel: "M3 5h18v14H3zM3 16l5-5 4 4 3-3 6 6M15.5 8.5h.01",
    widgets: "M4 4h7v7H4zM13 4h7v4h-7zM13 10h7v10h-7zM4 13h7v7H4z",
    pasta: "M3 6h6l2 2h10v11H3z",
    novapasta: "M3 6h6l2 2h10v11H3zM12 11v5M9.5 13.5h5",
    organizar: "M4 6h16M4 12h11M4 18h6",
    renomear: "M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4",
    personalizar: "M4 7h10M18 7h2M4 17h4M12 17h8M16 5v4M10 15v4",
    mais: "M12 5v14M5 12h14",
    apagar: "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13",
    engrenagem: "M12 8.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7zM12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1",
    misturar: "M3 7h4l10 10h4M18 14l3 3-3 3M3 17h4l3-3M14 10l3-3h4M18 4l3 3-3 3",
    olho: "M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12zM12 9.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5z",
    chave: "M8 15a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM11 11h10M18 11v3M15 11v2",
    info: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 11v6M12 7.5h.01",
    seta: "M9 5l7 7-7 7"
};

// os nomes dos ícones do tema que já usávamos → o nosso símbolo
var ALIAS = {
    "network-wireless": "wifi", "network-wireless-hidden": "wifi", "network-wired": "rede", "network-vpn": "chave",
    "preferences-system-bluetooth": "bluetooth", "bluetooth": "bluetooth",
    "video-display": "ecras", "preferences-desktop-display": "ecras", "user-desktop": "ecras",
    "audio-volume-high": "som", "audio-headphones": "som", "audio-input-microphone": "som",
    "battery-good": "energia", "preferences-desktop-theme": "aparencia", "preferences-desktop-icons": "dock",
    "view-grid": "janelas", "preferences-desktop-notification": "notificacoes", "search": "pesquisa", "edit-find": "pesquisa",
    "preferences-desktop-default-applications": "aplicativos", "security-high": "firewall", "security-medium": "firewall",
    "object-locked": "cadeado", "folder-locked": "cadeado", "dialog-password": "chave",
    "preferences-system-privacy": "privacidade", "network-server": "partilha", "folder-publicshare": "partilha",
    "utilities-terminal": "terminal", "preferences-desktop-keyboard": "teclado", "input-keyboard": "teclado",
    "input-mouse": "rato", "input-touchpad": "rato", "printer": "impressoras", "view-calendar": "calendarios",
    "edit-paste": "clipboard", "preferences-online-accounts": "contas", "system-users": "utilizadores",
    "preferences-desktop-user": "entrada", "preferences-desktop-locale": "regiao", "preferences-system-time": "datahora",
    "preferences-desktop-accessibility": "acessibilidade", "smartphone": "celular", "preferences-devices-pci": "drivers",
    "applications-games": "jogos", "windows": "windows", "carinaeos": "sistema", "carinaeos-orbita": "orbita",
    "system-software-update": "atualizacoes", "view-refresh": "atualizacoes", "carinaeos-casa": "casa", "tag": "etiquetas",
    "help-contents": "manual", "document-save": "manual", "preferences-desktop-wallpaper": "papel",
    "folder-open": "pasta", "folder": "pasta", "folder-new": "novapasta", "view-sort-ascending": "organizar",
    "edit-rename": "renomear", "configure": "personalizar", "list-add": "mais", "edit-delete": "apagar",
    "preferences-system": "engrenagem", "dialog-information": "info", "help-about": "info"
};

// as nossas cores: lótus, lilás, âmbar, e as de apoio (iguais em claro e escuro: são cores de destaque)
var COR = {
    lotus: "#7c5cff", lilas: "#9b7bff", ambar: "#e0a526", laranja: "#ee8340", rosa: "#e2557d", vermelho: "#e5484d",
    verde: "#35a46a", teal: "#14a89a", azul: "#4b84f5", ciano: "#1fa3d6", indigo: "#5d5fe0", grafite: "#5c6272"
};
var COR_DE = {
    wifi: "azul", rede: "ciano", bluetooth: "indigo", ecras: "lotus", som: "rosa", energia: "verde",
    aparencia: "lilas", dock: "lotus", janelas: "indigo", notificacoes: "vermelho", pesquisa: "grafite",
    aplicativos: "ciano", firewall: "laranja", cadeado: "ambar", privacidade: "indigo", partilha: "teal",
    terminal: "grafite", teclado: "grafite", rato: "grafite", impressoras: "grafite", calendarios: "vermelho",
    clipboard: "ambar", contas: "azul", utilizadores: "lilas", entrada: "lotus", regiao: "ciano", datahora: "laranja",
    acessibilidade: "azul", celular: "verde", drivers: "grafite", jogos: "rosa", windows: "azul", sistema: "lotus",
    orbita: "lotus", atualizacoes: "verde", casa: "laranja", etiquetas: "ambar", boasvindas: "lilas", manual: "teal",
    papel: "laranja", widgets: "lilas", pasta: "azul", novapasta: "azul", organizar: "grafite", renomear: "grafite",
    personalizar: "lotus", mais: "verde", apagar: "vermelho", engrenagem: "lotus", misturar: "grafite", olho: "indigo",
    chave: "ambar", info: "azul"
};

function nome(x) {
    x = String(x || "");
    if (P[x]) return x;
    return ALIAS[x] || "";
}
function cor(x) {
    var n = nome(x);
    return COR[COR_DE[n] || "lotus"];
}
function svg(x, traco, espessura) {
    var n = nome(x);
    if (!n) return "";
    return "data:image/svg+xml;utf8," + encodeURIComponent(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="' + (traco || "#ffffff")
        + '" stroke-width="' + (espessura || 2) + '" stroke-linecap="round" stroke-linejoin="round"><path d="'
        + P[n] + '"/></svg>');
}
