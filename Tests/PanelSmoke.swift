import AppKit
import SwiftUI

@main enum WindowTest {
    @MainActor static func main(){
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        let q=Quick()
        q.setupPanel()
        q.diagnosticDeadline=Date().addingTimeInterval(98)
        func finish(_ passed:Bool,_ message:String)->Never {
            q.hide()
            print(passed ? "PASS":"FAIL",message)
            exit(passed ? 0:1)
        }
        let size=NSSize(width:580,height:82)
        let image=NSImage(size:size)
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(origin:.zero,size:size).fill()
        ("Have a nice day" as NSString).draw(at:NSPoint(x:25,y:18),withAttributes:[.font:NSFont.systemFont(ofSize:36),.foregroundColor:NSColor.black])
        image.unlockFocus()
        let fixture=image.tiffRepresentation!
        let origin=NSScreen.main!.visibleFrame
        let point=NSPoint(x:origin.maxX-192,y:origin.maxY-80)
        Task { @MainActor in
            let start=Date()
            await RegionReader.shared.warm()
            print("Vision startup",Date().timeIntervalSince(start))
            q.recognize(fixture,at:point)
            let token=q.job
            q.windowDidResignKey(Notification(name:NSWindow.didResignKeyNotification,object:q.panel))
            guard q.panel.isVisible,q.job==token,q.regionSession else {finish(false,"lost on resign during OCR")}
        }
        Task { @MainActor in
            for _ in 0..<600 {
                try? await Task.sleep(nanoseconds:250_000_000)
                if q.page == .translate && !q.busy {
                    q.windowDidResignKey(Notification(name:NSWindow.didResignKeyNotification,object:q.panel))
                    try? await Task.sleep(nanoseconds:1_200_000_000)
                    let shown=q.panel.isVisible && q.panel.isOnActiveSpace && q.panel.occlusionState.contains(.visible)
                    let matches=q.text.contains("nice day") && !q.result.isEmpty && q.error.isEmpty
                    let currentScreen=NSScreen.screens.first{$0.frame.contains(point)}?.visibleFrame ?? origin
                    let frameOK=currentScreen.contains(q.panel.frame) && q.panel.level == .floating
                    print("placement",currentScreen,q.panel.frame,q.panel.level.rawValue,"region",q.regionSession)
                    print("translate",q.text,"->",q.result,"active visible",shown,"inside screen",frameOK)
                    guard shown,matches,frameOK else{finish(false,"result visibility or translation")}
                    q.hide()
                    guard !q.panel.isVisible,!q.regionSession,q.text.isEmpty else {finish(false,"dismissal")}
                    q.recognize(Data(),at:point)
                    try? await Task.sleep(nanoseconds:700_000_000)
                    q.windowDidResignKey(Notification(name:NSWindow.didResignKeyNotification,object:q.panel))
                    let errorVisible=q.panel.isVisible && q.panel.occlusionState.contains(.visible) && !q.error.isEmpty
                    guard errorVisible else {finish(false,"errors")}
                    q.hide()
                    q.autoChat=true
                    let sample="하늘 오늘 오후 8:15\ntrust me\nFox Today at 8:16 PM\nthat aged well (edited)"
                    guard let d=Dialogue.parse(sample) else{finish(false,"sample")}
                    let plan=ChatPlan(source:.en,target:.ko,style:q.register,model:q.engine,focus:d.text,background:"",turns:[],speakerIDs:d.ids)
                    q.autoCache=(plan,AIResult(translation:"나만 믿어\n말하자마자 이러네",note:"반어"),Date().addingTimeInterval(20))
                    q.regionSession=true
                    q.load(sample,immediate:true,at:point,region:true,discord:true)
                    for _ in 0..<100 where q.page != .answer {try? await Task.sleep(nanoseconds:100_000_000)}
                    guard q.page == .answer,q.billedText.contains("0 토큰"),q.result.contains("이러네") else{finish(false,"cache")}
                    q.reply()
                    guard q.source == .ko,q.target == .en,q.context.contains("aged"),!q.context.contains("Fox"),q.text.isEmpty,!q.autoDirection else {finish(false,"reply")}
                    q.chooseTarget(.ja);q.text="ㄲㅂ";q.register = .game
                    q.show(.translate);q.runTranslation()
                    guard q.result=="惜しい",q.target == .ja else{finish(false,"ja")}
                    q.chooseTarget(.en)
                    guard q.result=="nt",q.target == .en else{finish(false,"en")}
                    q.hide()
                    q.regionSession=true
                    q.load("Umi 오후 4:08\nHave a nice day\nGood luck",immediate:true,at:point,region:true,discord:true)
                    guard !q.autoWaiting,q.newJob != nil else{finish(false,"free route")}
                    for _ in 0..<80 where q.busy {try? await Task.sleep(nanoseconds:200_000_000)}
                    guard !q.busy,q.result.contains("\n"),q.error.isEmpty else{finish(false,"Mac batch")}
                    print("Mac batch",q.result)
                    q.hide()
                    q.register = .casual
                    q.regionSession=true
                    q.load("Nova Today at 8:15 PM\nI was going to ask\nAlex to join us on Discord.\nRin Today at 8:16 PM\nbrb!",immediate:true,at:point,region:false,discord:true)
                    for _ in 0..<120 where q.busy {try? await Task.sleep(nanoseconds:200_000_000)}
                    print("English names + wraps",q.result)
                    guard q.activeDialogue?.bodies.count==2,q.result.contains("Discord"),q.result.contains("Alex"),q.result.contains("잠깐 갔다 올게!"),q.result.range(of:"[가-힣]",options:.regularExpression) != nil,!q.result.contains("I was going"),!q.result.contains("QZ") else{finish(false,"English names")}
                    q.hide()
                    q.regionSession=true
                    q.load("Steamで一緒に\nMinecraftをやろう！",immediate:true,at:point,region:false,discord:true)
                    for _ in 0..<120 where q.busy {try? await Task.sleep(nanoseconds:200_000_000)}
                    print("JP names + wraps",q.result,q.error)
                    guard q.activeDialogue?.bodies.count==1,q.result.contains("Steam"),q.result.contains("Minecraft"),!q.result.contains("QZ"),q.result.range(of:"[가-힣]",options:.regularExpression) != nil else{finish(false,"Japanese names")}
                    q.hide()
                    for (message,a,b) in [("Tell Alex that\nDiscord is working again.", "Alex","Discord"),("Steamで\nMinecraftを買ったよ。","Steam","Minecraft")] {
                        q.regionSession=true
                        q.load(message,immediate:true,at:point,region:false,discord:true)
                        guard q.newJob != nil else{finish(false,"expected Mac engine")}
                        for _ in 0..<120 where q.busy {try? await Task.sleep(nanoseconds:200_000_000)}
                        print("Mac names",q.result)
                        guard q.activeDialogue?.bodies.count==1,q.result.contains(a),q.result.contains(b),!q.result.contains("QZ"),q.result.range(of:"[가-힣]",options:.regularExpression) != nil else{finish(false,"Mac names")}
                        q.hide()
                    }
                    let quick="Uma 오후 8:30\nbrb\nRei 오후 8:31\nikr"
                    let before=q.budget.used
                    q.regionSession=true
                    q.load(quick,immediate:true,at:point,region:true,discord:true)
                    guard !q.busy,q.page == .translate,q.result=="잠깐 갔다 올게\n내 말이" else{finish(false,"immediate local")}
                    try? await Task.sleep(nanoseconds:240_000_000)
                    guard q.autoWaiting && !q.busy && !q.result.isEmpty else{finish(false,"preview while AI pending")}
                    try? await Task.sleep(nanoseconds:600_000_000)
                    guard q.page == .answer && !q.localPreview.isEmpty && q.budget.used>before else{finish(false,"AI cost")}
                    q.hide()
                    let budget=q.budget
                    let previous=budget.used
                    budget.store.set(MonthlyBudget.limit,forKey:budget.costKey)
                    defer {budget.store.set(previous,forKey:budget.costKey)}
                    q.clearCache();q.regionSession=true
                    q.load(quick,immediate:true,at:point,region:true,discord:true)
                    try? await Task.sleep(nanoseconds:200_000_000)
                    guard q.page == .translate && q.modeHint.contains("$10") && !q.result.isEmpty && q.cloudTask==nil else{finish(false,"auto cap")}
                    q.writeMine(reply:false);q.text="ㄲㅂ";q.chooseTarget(.ja);q.sendChat()
                    guard q.page == .translate && q.modeHint.contains("$10") && q.result=="惜しい" && q.cloudTask==nil else{finish(false,"manual cap")}
                    budget.store.set(previous,forKey:budget.costKey)
                    finish(true,"region, focus, cache, reply, EN/JA, preview before AI, shared manual + auto budget")
                }
                if q.page == .scan && !q.error.isEmpty {finish(false,q.error)}
            }
            finish(false,"timeout")
        }
        app.run()
    }
}
