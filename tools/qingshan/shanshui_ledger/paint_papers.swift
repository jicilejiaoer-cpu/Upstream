import Foundation
import AppKit
import CoreGraphics

let repoRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let outDir = repoRoot.appendingPathComponent("game/tasks/shanshui_ledger/assets")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func makeFont(_ size: CGFloat, bold: Bool = false) -> NSFont {
    let names = bold
        ? ["STSongti-SC-Bold", "Songti SC Bold", "STSongti-SC-Regular", "PingFangSC-Semibold"]
        : ["STSongti-SC-Regular", "Songti SC", "STSong", "PingFangSC-Regular"]
    for n in names {
        if let f = NSFont(name: n, size: size) { return f }
    }
    return NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
}

func color(_ hex: UInt32, _ a: CGFloat = 1.0) -> NSColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
}

func saveWebp(image: NSImage, name: String, quality: Int = 86) throws {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "paint", code: 1)
    }
    let tmpPng = URL(fileURLWithPath: "/tmp/\(name).png")
    let outWebp = outDir.appendingPathComponent("\(name).webp")
    try png.write(to: tmpPng)
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/cwebp")
    p.arguments = ["-quiet", "-q", "\(quality)", tmpPng.path, "-o", outWebp.path]
    try p.run()
    p.waitUntilExit()
    try? FileManager.default.removeItem(at: tmpPng)
    print("Painted \(outWebp.lastPathComponent)")
}

func paintCanvas(w: Int, h: Int, bgHex: UInt32 = 0xE7DBC0, grainSeed: UInt64 = 2015, draw: (CGContext, CGFloat, CGFloat) -> Void) -> NSImage {
    let size = NSSize(width: w, height: h)
    let img = NSImage(size: size)
    img.lockFocusFlipped(true)
    let ctx = NSGraphicsContext.current!.cgContext
    let W = CGFloat(w), H = CGFloat(h)

    // Base aged paper
    color(bgHex).setFill()
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // Subtle organic fiber speckling (deterministic LCG)
    var state: UInt64 = grainSeed &* 6364136223846793005 &+ 1442695040888963407
    func rnd() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
    }
    for _ in 0..<(w * h / 45) {
        let rx = rnd() * W
        let ry = rnd() * H
        let dark = rnd() > 0.5
        (dark ? color(0x6D5A3E, 0.045) : color(0xFFF9E9, 0.055)).setFill()
        ctx.fill(CGRect(x: rx, y: ry, width: 1.5 + rnd() * 2.5, height: 1.2 + rnd() * 1.5))
    }

    draw(ctx, W, H)

    // Soft aged edge vignette
    color(0x5E4A32, 0.14).setStroke()
    ctx.setLineWidth(6)
    ctx.stroke(CGRect(x: 3, y: 3, width: W - 6, height: H - 6))
    img.unlockFocus()
    return img
}

func drawText(_ text: String, at rect: CGRect, size: CGFloat, bold: Bool = false, hex: UInt32 = 0x2A241B, align: NSTextAlignment = .left, lineSpacing: CGFloat = 4) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineSpacing = lineSpacing
    let attrs: [NSAttributedString.Key: Any] = [
        .font: makeFont(size, bold: bold),
        .foregroundColor: color(hex),
        .paragraphStyle: para
    ]
    (text as NSString).draw(in: rect, withAttributes: attrs)
}

func drawSquareSeal(ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, lines: [String]) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    ctx.rotate(by: -0.06)
    let r = CGRect(x: -size/2, y: -size/2, width: size, height: size)
    color(0xAE2B1D, 0.14).setFill()
    ctx.fill(r)
    color(0xAE2B1D, 0.92).setStroke()
    ctx.setLineWidth(4.0)
    ctx.stroke(r)
    ctx.setLineWidth(1.6)
    ctx.stroke(r.insetBy(dx: 6, dy: 6))
    let maxChars = lines.map { $0.count }.max() ?? 2
    let fsize = size * (maxChars >= 4 ? 0.19 : (maxChars == 3 ? 0.24 : 0.30))
    let joined = lines.joined(separator: "\n")
    let topPad = size * (maxChars >= 4 ? 0.22 : 0.15)
    drawText(joined, at: CGRect(x: -size/2 + 4, y: -size/2 + topPad, width: size - 8, height: size - topPad),
             size: fsize, bold: true, hex: 0xA8281B, align: .center, lineSpacing: 4)
    ctx.restoreGState()
}

// 1. Hall Signboard 「文化礼堂」 (768x256)
let signImg = paintCanvas(w: 768, h: 256, bgHex: 0xECE5D5, grainSeed: 101) { ctx, W, H in
    let plaque = CGRect(x: 96, y: 36, width: W - 192, height: H - 72)
    color(0x7C241B).setFill()
    ctx.fill(plaque)
    color(0xD8BC83).setStroke()
    ctx.setLineWidth(4)
    ctx.stroke(plaque.insetBy(dx: 10, dy: 10))
    drawText("文  化  礼  堂", at: CGRect(x: 96, y: 74, width: W - 192, height: 120),
             size: 86, bold: true, hex: 0xF3E6C3, align: .center)
}
try saveWebp(image: signImg, name: "hall_signboard")

// 2. Noticeboard BEFORE (768x512)
let noticeBefore = paintCanvas(w: 768, h: 512, bgHex: 0xE6D9BB, grainSeed: 202) { ctx, W, H in
    color(0x7C5B39, 0.8).setStroke()
    ctx.setLineWidth(3)
    ctx.stroke(CGRect(x: 24, y: 24, width: W - 48, height: H - 48))
    color(0x8C2B1E).setFill()
    ctx.fill(CGRect(x: 24, y: 24, width: W - 48, height: 76))
    drawText("青山村村务宣传栏 · 议事通知", at: CGRect(x: 40, y: 40, width: W - 80, height: 50),
             size: 36, bold: true, hex: 0xF6ECCF, align: .center)
    drawText("关于公开核验「善水基金」首笔启动资金的通知", at: CGRect(x: 54, y: 126, width: W - 108, height: 48),
             size: 28, bold: true, hex: 0x2B241A, align: .center)
    let body = """
    各位乡亲：
      为保障龙坞水库上游竹林停用除草剂后的林农保底收益与人工抚育工钱，大自然保护协会联合万向信托·中国自然保护公益信托拟向青山村善水基金专户注入首期启动资金叁拾叁万元。
      请携老陈核算账页、龙坞北溪 LW-N1 水样监测单、王家竹林委托契，到旧文化礼堂门边公账桌当众核对入账。
    """
    drawText(body, at: CGRect(x: 58, y: 184, width: W - 116, height: 220), size: 22, hex: 0x332B20, lineSpacing: 8)
    drawText("2015 年秋 · 青山村村委  示", at: CGRect(x: 58, y: 422, width: W - 116, height: 40),
             size: 22, bold: true, hex: 0x5B3522, align: .right)
}
try saveWebp(image: noticeBefore, name: "notice_before")

// 3. Noticeboard AFTER (768x512)
let noticeAfter = paintCanvas(w: 768, h: 512, bgHex: 0xECE0C3, grainSeed: 203) { ctx, W, H in
    color(0x7C5B39, 0.85).setStroke()
    ctx.setLineWidth(3)
    ctx.stroke(CGRect(x: 24, y: 24, width: W - 48, height: H - 48))
    color(0x2F5943).setFill()
    ctx.fill(CGRect(x: 24, y: 24, width: W - 48, height: 76))
    drawText("善水基金收支公示榜（第 1 期）", at: CGRect(x: 40, y: 40, width: W - 80, height: 50),
             size: 36, bold: true, hex: 0xF7EED6, align: .center)
    let rows = [
        ("入账事由", "龙坞水源保护启动捐赠（三证齐备核验通过）"),
        ("来 款 方", "万向信托 · 中国自然保护公益信托"),
        ("专户入账", "人民币 叁拾叁万元整（+33 枚善水筹码）"),
        ("专项用途", "龙坞上游竹林生态补偿及人工除草劳务支出"),
        ("公开监督", "村委公账与科学顾问一票否决机制同步生效")
    ]
    var y: CGFloat = 128
    for (k, v) in rows {
        color(0xD9CAA6, 0.45).setFill()
        ctx.fill(CGRect(x: 48, y: y - 4, width: W - 96, height: 48))
        drawText(k, at: CGRect(x: 60, y: y + 4, width: 140, height: 36), size: 22, bold: true, hex: 0x6A271B)
        drawText(v, at: CGRect(x: 200, y: y + 4, width: 510, height: 36), size: 21, hex: 0x262119)
        y += 58
    }
    drawSquareSeal(ctx: ctx, cx: W - 122, cy: H - 112, size: 108, lines: ["善水公账", "公示生效"])
    drawText("2015 年秋 · 账页长驻旧礼堂，随时可查", at: CGRect(x: 56, y: 432, width: 520, height: 36),
             size: 20, bold: true, hex: 0x2F5943)
}
try saveWebp(image: noticeAfter, name: "notice_after")

// 4. Watershed Sketch with 3 Evidence Drop Slots (1024x704)
let sketchImg = paintCanvas(w: 1024, h: 704, bgHex: 0xE5D8B9, grainSeed: 304) { ctx, W, H in
    // Double ink border
    color(0x5E4B35, 0.78).setStroke()
    ctx.setLineWidth(3)
    ctx.stroke(CGRect(x: 22, y: 22, width: W - 44, height: H - 44))
    ctx.setLineWidth(1.2)
    ctx.stroke(CGRect(x: 30, y: 30, width: W - 60, height: H - 60))

    drawText("龙坞水库上游汇水区手绘草图", at: CGRect(x: 46, y: 42, width: W - 92, height: 48),
             size: 34, bold: true, hex: 0x2D261D, align: .center)
    drawText("上游护林 — 中游测水 — 下游生计 · 三证对位归档卷", at: CGRect(x: 46, y: 86, width: W - 92, height: 30),
             size: 19, hex: 0x5B4D38, align: .center)

    // Hand-drawn mountain contour lines (north slope)
    color(0x6D7A5B, 0.36).setStroke()
    ctx.setLineWidth(2.4)
    for k in 0..<5 {
        let off = CGFloat(k) * 28
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 68, y: 250 + off))
        ctx.addCurve(to: CGPoint(x: 470, y: 185 + off),
                     control1: CGPoint(x: 180, y: 135 + off),
                     control2: CGPoint(x: 340, y: 150 + off))
        ctx.strokePath()
    }

    // Longwu Reservoir water body (upper right) & North Creek flowing down
    color(0x4E7C78, 0.28).setFill()
    ctx.beginPath()
    ctx.move(to: CGPoint(x: 680, y: 150))
    ctx.addCurve(to: CGPoint(x: 940, y: 220), control1: CGPoint(x: 780, y: 118), control2: CGPoint(x: 910, y: 150))
    ctx.addCurve(to: CGPoint(x: 760, y: 390), control1: CGPoint(x: 965, y: 315), control2: CGPoint(x: 860, y: 395))
    ctx.addCurve(to: CGPoint(x: 645, y: 255), control1: CGPoint(x: 690, y: 360), control2: CGPoint(x: 635, y: 310))
    ctx.closePath()
    ctx.fillPath()

    // Winding North Creek line connecting Bamboo -> Creek Mouth -> Village Wages
    color(0x3B6C6A, 0.72).setStroke()
    ctx.setLineWidth(5.5)
    ctx.beginPath()
    ctx.move(to: CGPoint(x: 245, y: 250))
    ctx.addCurve(to: CGPoint(x: 660, y: 270), control1: CGPoint(x: 410, y: 220), control2: CGPoint(x: 520, y: 310))
    ctx.addCurve(to: CGPoint(x: 495, y: 515), control1: CGPoint(x: 720, y: 390), control2: CGPoint(x: 610, y: 455))
    ctx.strokePath()
    drawText("龙坞水库", at: CGRect(x: 745, y: 200, width: 170, height: 34), size: 22, bold: true, hex: 0x2F5654, align: .center)
    drawText("北溪来水沟 →", at: CGRect(x: 375, y: 235, width: 180, height: 28), size: 17, hex: 0x3A5E5C, align: .center)

    // 3 dashed drop slot frames
    let slots: [(CGRect, String, String)] = [
        (CGRect(x: 74, y: 148, width: 286, height: 210), "① 上游北坡竹林区", "请摆放：王家竹林委托契"),
        (CGRect(x: 590, y: 148, width: 286, height: 210), "② 北溪入库口 · LW-N1", "请压放：库岸水样监测单"),
        (CGRect(x: 330, y: 422, width: 364, height: 216), "③ 护林生计与除草工价卷", "请夹入：老陈核算账页")
    ]
    for (rect, title, hint) in slots {
        color(0xF3E8CE, 0.56).setFill()
        ctx.fill(rect)
        ctx.saveGState()
        color(0x8C3A28, 0.78).setStroke()
        ctx.setLineWidth(2.6)
        ctx.setLineDash(phase: 0, lengths: [10, 7])
        ctx.stroke(rect)
        ctx.restoreGState()
        drawText(title, at: CGRect(x: rect.minX + 12, y: rect.minY + 18, width: rect.width - 24, height: 34),
                 size: 22, bold: true, hex: 0x722A1D, align: .center)
        drawText(hint, at: CGRect(x: rect.minX + 12, y: rect.midY - 8, width: rect.width - 24, height: 40),
                 size: 18, hex: 0x5A4C38, align: .center)
    }
}
try saveWebp(image: sketchImg, name: "watershed_sketch")

// 5. Three Evidence Sheets (512x640 each)
func paintEvidence(name: String, header: String, tag: String, accent: UInt32, lines: [String], seal: [String], seed: UInt64) throws {
    let img = paintCanvas(w: 512, h: 640, bgHex: 0xEFE4C8, grainSeed: seed) { ctx, W, H in
        color(accent, 0.85).setStroke()
        ctx.setLineWidth(4)
        ctx.stroke(CGRect(x: 20, y: 20, width: W - 40, height: H - 40))
        color(accent).setFill()
        ctx.fill(CGRect(x: 20, y: 20, width: W - 40, height: 68))
        drawText(tag, at: CGRect(x: 30, y: 34, width: W - 60, height: 42), size: 26, bold: true, hex: 0xFAF2DC, align: .center)
        drawText(header, at: CGRect(x: 34, y: 108, width: W - 68, height: 50), size: 30, bold: true, hex: 0x262018, align: .center)

        var y: CGFloat = 178
        for line in lines {
            color(0xB8A582, 0.55).setStroke()
            ctx.setLineWidth(1.2)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 42, y: y + 48))
            ctx.addLine(to: CGPoint(x: W - 42, y: y + 48))
            ctx.strokePath()
            drawText(line, at: CGRect(x: 44, y: y, width: W - 88, height: 50), size: 22, hex: 0x332B20)
            y += 62
        }
        drawSquareSeal(ctx: ctx, cx: W - 112, cy: H - 108, size: 96, lines: seal)
    }
    try saveWebp(image: img, name: name)
}

try paintEvidence(
    name: "doc_chen_accounts",
    header: "老陈生计核算账页",
    tag: "任务一凭据 · 塔边菜场",
    accent: 0x8F4A24,
    lines: [
        "核对人：竹农 老陈",
        "停药保底：林地流转保底补偿",
        "抚育工钱：人工除草务工单列",
        "两笔账分栏贴妥，按季直发",
        "附注：心里踏实，愿带头停药"
    ],
    seal: ["老陈", "画押"],
    seed: 401
)

try paintEvidence(
    name: "doc_sample_sheet",
    header: "龙坞水库基线监测单",
    tag: "任务二凭据 · 北溪入库口",
    accent: 0x2E5F5E,
    lines: [
        "点位编号：LW-N1（北溪口）",
        "基线读数：水质 20 · Ⅳ 类",
        "瓶签标注：经纬水口可复测",
        "采样水色：微浊带除草剂涩气",
        "附注：停药后同点复测对照"
    ],
    seal: ["LW-N1", "归档"],
    seed: 402
)

try paintEvidence(
    name: "doc_wang_charter",
    header: "竹林经营权委托契",
    tag: "任务三凭据 · 王家首印",
    accent: 0x7E2A20,
    lines: [
        "委托农户：老村长 王康云",
        "托付林地：龙坞上游北坡毛竹",
        "约定条款：停用除草剂化肥",
        "生态底线：保留 2 次一票否决",
        "附注：带头托付，盼公账落地"
    ],
    seal: ["王康云", "首印"],
    seed: 403
)

// 6. Open Public Ledger Spread: BLANK and SEALED (1024x704)
func paintLedger(sealed: Bool) throws {
    let img = paintCanvas(w: 1024, h: 704, bgHex: 0xF1E7CE, grainSeed: sealed ? 502 : 501) { ctx, W, H in
        // Center spine fold shadow
        color(0x523E29, 0.24).setFill()
        ctx.fill(CGRect(x: W/2 - 14, y: 0, width: 28, height: H))
        color(0x3B2B1B, 0.55).setStroke()
        ctx.setLineWidth(2.5)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: W/2, y: 0))
        ctx.addLine(to: CGPoint(x: W/2, y: H))
        ctx.strokePath()

        // Left & right traditional red column frames
        for box in [CGRect(x: 34, y: 34, width: W/2 - 64, height: H - 68),
                    CGRect(x: W/2 + 30, y: 34, width: W/2 - 64, height: H - 68)] {
            color(0x8D3424, 0.72).setStroke()
            ctx.setLineWidth(2.4)
            ctx.stroke(box)
            ctx.setLineWidth(1.0)
            ctx.stroke(box.insetBy(dx: 7, dy: 7))
        }

        // Left page: Title & Evidence Link Summary
        drawText("善 水 基 金 公 账", at: CGRect(x: 48, y: 66, width: W/2 - 92, height: 54),
                 size: 38, bold: true, hex: 0x7A2319, align: .center)
        drawText("第 壹 页  ·  龙坞水源保护启动捐赠", at: CGRect(x: 48, y: 124, width: W/2 - 92, height: 32),
                 size: 20, hex: 0x564632, align: .center)

        let leftNotes = [
            "记账时间：2015 年秋",
            "公开地点：青山村委旁旧文化礼堂",
            "查验凭据：",
            "  一、塔边老陈生计核算账页",
            "  二、龙坞水库 LW-N1 水样单",
            "  三、竹坡王康云首户委托契",
            "",
            "本页公开张榜，乡亲随时可核。"
        ]
        var ly: CGFloat = 192
        for ln in leftNotes {
            drawText(ln, at: CGRect(x: 68, y: ly, width: W/2 - 120, height: 34), size: 22, hex: 0x2B241B)
            ly += 46
        }

        // Right page: 4 Verifiable Ledger Rows + Seal Box
        drawText("首期入账核验栏", at: CGRect(x: W/2 + 46, y: 62, width: W/2 - 92, height: 42),
                 size: 28, bold: true, hex: 0x7A2319, align: .center)

        let fields: [(String, String)] = [
            ("① 来款方", "万向信托 · 中国自然保护公益信托"),
            ("② 收款专户", "青山村善水基金专户"),
            ("③ 入账金额", "人民币 叁拾叁万元整（33 枚筹码）"),
            ("④ 资金用途", "龙坞水源地竹林生态补偿及人工除草")
        ]
        var ry: CGFloat = 128
        for (k, v) in fields {
            color(0xDFD0AE, 0.42).setFill()
            ctx.fill(CGRect(x: W/2 + 52, y: ry, width: W/2 - 104, height: 84))
            color(0x9A7F58, 0.65).setStroke()
            ctx.setLineWidth(1.2)
            ctx.stroke(CGRect(x: W/2 + 52, y: ry, width: W/2 - 104, height: 84))
            drawText(k, at: CGRect(x: W/2 + 66, y: ry + 8, width: 160, height: 28), size: 19, bold: true, hex: 0x7A2319)
            drawText(v, at: CGRect(x: W/2 + 66, y: ry + 38, width: W/2 - 130, height: 36), size: 21, bold: true, hex: 0x221C15)
            ry += 98
        }

        // Seal landing box at bottom right
        let sealBox = CGRect(x: W/2 + 276, y: 526, width: 170, height: 118)
        color(0x8D3424, 0.55).setStroke()
        ctx.setLineWidth(1.8)
        ctx.stroke(sealBox)
        drawText("公账收讫印", at: CGRect(x: sealBox.minX, y: sealBox.minY + 42, width: sealBox.width, height: 32),
                 size: 20, hex: 0x8C7355, align: .center)
        drawText("核验无误后加盖", at: CGRect(x: W/2 + 58, y: 556, width: 205, height: 64), size: 19, hex: 0x544533)

        if sealed {
            drawSquareSeal(ctx: ctx, cx: sealBox.midX, cy: sealBox.midY, size: 116, lines: ["善水基金", "收讫入账"])
            drawText("✓ 已核验入账  +33 万元", at: CGRect(x: W/2 + 58, y: 598, width: 215, height: 34),
                     size: 20, bold: true, hex: 0x265C3D)
        }
    }
    try saveWebp(image: img, name: sealed ? "ledger_open_sealed" : "ledger_open_blank")
}

try paintLedger(sealed: false)
try paintLedger(sealed: true)
print("ALL_PAPERS_DONE")
