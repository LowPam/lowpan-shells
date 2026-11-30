// LowPan Tiling — tamanho físico das telas (Copyright (c) 2026 LowPan Shells, MIT).
//
// Regra "flutua só em tela grande" (2026-11-29): apps da lista floatingClassTelaPequena (padrão: o Nautilus) que estão
// no "sempre flutuar" abrem na faixa, como os outros, quando a tela tem menos de telaPequenaPolegadas (padrão 18").
//
// O script do KWin não recebe o tamanho físico das telas (Output só tem nome, fabricante, modelo e geometria). Quem
// informa é o relatório do próprio KWin (org.kde.KWin /KWin supportInformation: "Name: DP-1" … "Physical size:
// 790x350mm"), pedido ao iniciar e a cada mudança de telas. Tela sem tamanho (0x0: projetor, VM) conta como grande.

class LpTelas {
  /** nome da saída → polegadas (diagonal) */
  private static polegadas: { [saida: string]: number } = {};

  public static carregar() {
    if (!LOWPAN_ROOT) return;
    try {
      const c: any = Qt.createQmlObject(
        'import org.kde.kwin; DBusCall { service: "org.kde.KWin"; path: "/KWin"; dbusInterface: "org.kde.KWin"; method: "supportInformation" }',
        LOWPAN_ROOT as object
      );
      c.finished.connect((ret: any[]) => {
        try {
          LpTelas.polegadas = LpTelas.ler(String(ret[0]));
          lpDebug("telas: " + JSON.stringify(LpTelas.polegadas));
        } finally {
          c.destroy();
        }
      });
      c.failed.connect(() => {
        lpDebug("telas: supportInformation falhou");
        c.destroy();
      });
      c.call();
    } catch (e) {
      lpDebug("telas: " + e);
    }
  }

  /** lê os blocos "Name: …" / "Physical size: LxAmm" da seção de telas do relatório */
  public static ler(texto: string): { [saida: string]: number } {
    const r: { [saida: string]: number } = {};
    let nome = "";
    for (const linha of texto.split("\n")) {
      const n = /^Name:\s*(.+?)\s*$/.exec(linha);
      if (n) {
        nome = n[1];
        continue;
      }
      const t = /^Physical size:\s*(\d+)x(\d+)\s*mm/.exec(linha);
      if (t && nome) {
        const w = Number(t[1]);
        const h = Number(t[2]);
        if (w > 0 && h > 0) r[nome] = Math.sqrt(w * w + h * h) / 25.4;
        nome = "";
      }
    }
    return r;
  }

  /** a tela da janela é pequena (tamanho conhecido e abaixo do limite) */
  public static pequena(window: Window): boolean {
    const out: any = (window as any).output;
    const nome = out && out.name ? String(out.name) : "";
    const pol = LpTelas.polegadas[nome];
    if (!pol) return false;
    let limite = 18;
    try {
      limite = Number(KWIN.readConfig("telaPequenaPolegadas", 18)) || 18;
    } catch (e) {
      /* padrão */
    }
    return pol < limite;
  }

  /** o app flutua só em tela grande (lista floatingClassTelaPequena; sem a chave, o Nautilus) */
  public static soTelaGrande(window: Window): boolean {
    let raw = "org.gnome.Nautilus";
    try {
      raw = String(KWIN.readConfig("floatingClassTelaPequena", "org.gnome.Nautilus"));
    } catch (e) {
      /* padrão */
    }
    const lista = raw
      .split(",")
      .map((p) => p.trim())
      .filter((p) => p != "");
    return KWinWindow.lpInList(lista, window);
  }
}
