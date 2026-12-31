import SwiftUI
import Translation
import AVFoundation
import Carbon.HIToolbox

enum Page {case home,scan,games,translate,result,assistant,settings,compose,answer}

@MainActor final class Quick:NSObject,ObservableObject,NSApplicationDelegate,NSWindowDelegate {
    @Published var page=Page.home
    @Published var calls=[GameCall]()
    @Published var text=""
    @Published var result=""
    @Published var label=""
    @Published var error=""
    @Published var source=Lang.ko
    @Published var target=Lang.en
    @Published var busy=false
    @Published var copied=""
    @Published var newJob:UUID?
    @Published var question=""
    @Published var register=Register(rawValue:UserDefaults.standard.string(forKey:"register") ?? "") ?? .casual {
        didSet{UserDefaults.standard.set(register.rawValue,forKey:"register")}
    }
    @Published var engine=Engine(rawValue:UserDefaults.standard.string(forKey:"engine") ?? "") ?? .luna {
        didSet{UserDefaults.standard.set(engine.rawValue,forKey:"engine")}
    }
    @Published var context=""
    @Published var writing=false
    @Published var ongoing=false
    @Published var thread=ThreadBuffer()
    @Published var explanation=""
    @Published var billedText=""
    @Published var lastPage=Page.home
    var expiry:Timer?
    var cloudTask:Task<Void,Never>?
    var lastAnswer:(ChatPlan,AIResult)?
    @Published var regionSession=false
    @Published var autoChat=UserDefaults.standard.bool(forKey:"qaAutoChat") {
        didSet {
            UserDefaults.standard.set(autoChat,forKey:"qaAutoChat")
            if !autoChat {clearCache()}
        }
    }
    @Published var savedNames=UserDefaults.standard.string(forKey:"qa.names") ?? "" {
        didSet {
            UserDefaults.standard.set(savedNames,forKey:"qa.names")
            clearCache();lastAnswer=nil
        }
    }
    var protectedNames:[String] {
        Names.custom(savedNames)+(activeDialogue?.names.filter{$0.count>=2} ?? [])
    }
    @Published var dialogue:Dialogue?
    @Published var modeHint=""
    @Published var autoWaiting=false
    @Published var localPreview=""
    var improveAfterLocal=false
    var localRows=[String?]()
    var autoCache:(plan:ChatPlan,result:AIResult,expires:Date)?
    var cacheTimer:Timer?
    var activeDialogue:Dialogue? {dialogue?.text==text ? dialogue:nil}
    func clearCache(){autoCache=nil;cacheTimer?.invalidate();cacheTimer=nil}
    @Published var canReadRegion=false
    @Published var trigger=Trigger(rawValue:UserDefaults.standard.string(forKey:"translationTrigger") ?? "") ?? .optionQ
    @Published var shortcutIssue=""
    let speaker=AVSpeechSynthesizer()
    var panel:Floating!
    var tray:NSStatusItem!
    var autoDirection=true
    var job=UUID()
    var anchor=CGPoint.zero
    var hotkey:EventHotKeyRef?
    var capturing=false
    var recognitionTask:Task<Void,Never>?
    var lastTrigger:TimeInterval?
    var diagnosticDeadline=Date.distantPast
    var rateDate:Date?
    var code:Bool {Utility.code(String(text.prefix(3000)))}
    var preferred:Lang {
        get{Lang(rawValue:UserDefaults.standard.string(forKey:"target") ?? "en") ?? .en}
        set{UserDefaults.standard.set(newValue.rawValue,forKey:"target")}
    }
    func setupPanel(){
        panel=Floating(contentRect:NSRect(x:0,y:0,width:440,height:530),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title="QuickAction";panel.delegate=self;panel.isReleasedWhenClosed=false
        panel.level = .normal
        panel.backgroundColor = .clear;panel.isOpaque=false;panel.hasShadow=true;panel.hidesOnDeactivate=false
        panel.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary,.ignoresCycle]
        let host=NSHostingView(rootView:Palette(q:self))
        host.sizingOptions=[];panel.contentView=host
        panel.cancel={ [weak self] in self?.hide() }
    }
    func applicationDidFinishLaunching(_ notification:Notification){
        NSApp.setActivationPolicy(.accessory)
        setupTray()
        setupPanel()
        setupKeys()
        Task(priority:.userInitiated){
            let start=ProcessInfo.processInfo.systemUptime
            await RegionReader.shared.warm()
            let ms=Int((ProcessInfo.processInfo.systemUptime-start)*1000)
            diagnose("ocr-ready-ms=\(ms)")
        }
        _=Task.detached(priority:.utility){_ = GameChat.index.count}
        if CommandLine.arguments.contains("--check-startup"){
            diagnosticDeadline=Date().addingTimeInterval(300)
            let info="budgetUSD=\(MonthlyBudget.limit/1_000_000_000) binding=\(trigger.rawValue) shortcut=\(hotkey != nil) region=\(CGPreflightScreenCaptureAccess()) chatAI=\(autoChat)\n"
            FileHandle.standardOutput.write(Data(info.utf8))
        }
        if CommandLine.arguments.contains("--setup-permissions"){
            DispatchQueue.main.async {self.setupPermissions()}
        }
        NSApp.servicesProvider=self
        NSUpdateDynamicServices()
        _=NSEvent.addLocalMonitorForEvents(matching:.keyDown){ [weak self] event in
            guard let self,self.panel.isKeyWindow,self.panel.attachedSheet==nil else{return event}
            if event.keyCode==53 {self.hide();return nil}
            if event.modifierFlags.contains(.command),event.keyCode==36,self.page == .home {self.translate();return nil}
            return event
        }
        _=Task.detached(priority:.utility){_ = Reading.dictionary.count}
        if CommandLine.arguments.contains("--show"){
            UserDefaults.standard.set(true,forKey:"opened");home()
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {home();return true}
    func setupTray(){
        tray=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        tray.autosaveName="QuickAction"
        if let b=tray.button {
            b.image=NSImage(systemSymbolName:"bolt.bubble",accessibilityDescription:"QuickAction") ?? NSImage(systemSymbolName:"bolt.fill",accessibilityDescription:"QuickAction")
            b.image?.isTemplate=true;b.toolTip="QuickAction · "+actionName;b.target=self;b.action=#selector(toggle)
            b.sendAction(on:[.leftMouseUp,.rightMouseUp])
        }
        let menu=NSMenu(),edit=NSMenu(title:"편집")
        for (name,sel,key) in [("잘라내기","cut:","x"),("복사","copy:","c"),("붙여넣기","paste:","v"),("전체 선택","selectAll:","a"),("실행 취소","undo:","z")]{
            edit.addItem(withTitle:name,action:NSSelectorFromString(sel),keyEquivalent:key)
        }
        let root=NSMenuItem();menu.addItem(root);root.submenu=edit;NSApp.mainMenu=menu
    }
    @objc func toggle(){
        guard let b=tray.button else{return}
        if NSApp.currentEvent?.type == .rightMouseUp {
            let m=NSMenu()
            for (name,sel) in [(actionName,#selector(capture)),("도구 열기",#selector(home)),("클립보드 가져오기",#selector(paste)),("설정",#selector(settings)),("QuickAction 종료",#selector(quit))] {
                m.addItem(withTitle:name,action:sel,keyEquivalent:"").target=self
            }
            m.popUp(positioning:nil,at:CGPoint(x:0,y:b.bounds.height+5),in:b)
        }else if panel.isVisible {hide()}else{home()}
    }
    @objc func quit(){NSApp.terminate(nil)}
    func windowDidResignKey(_ notification:Notification){
        guard !regionSession else{return}
        if panel.attachedSheet==nil && !busy {hide()}
    }
    func hide(){
        guard panel.attachedSheet==nil else{return}
        recognitionTask?.cancel();recognitionTask=nil
        cloudTask?.cancel();cloudTask=nil;lastAnswer=nil;context="";explanation="";lastPage = .home
        job=UUID();newJob=nil;busy=false;speaker.stopSpeaking(at:.immediate)
        panel.orderOut(nil)
        regionSession=false;panel.level = .normal
        dialogue=nil;modeHint="";autoWaiting=false;writing=false;improveAfterLocal=false;localRows=[];localPreview=""
        calls=[];text="";result="";question="";error="";copied=""
    }
    @objc func home(){writing=false;show(.home)}
    @objc func settings(){lastPage=page == .compose ? .compose:.home;show(.settings)}
    func show(_ next:Page,at point:CGPoint?=nil){
        guard panel.attachedSheet==nil else{return}
        cloudTask?.cancel();cloudTask=nil
        autoWaiting=false;improveAfterLocal=false;localRows=[]
        job=UUID();newJob=nil;busy=false;copied="";error="";rateDate=nil
        if next != .scan && next != .translate && next != .answer && next != .compose {regionSession=false}
        if next == .settings {refreshPermissions()}
        if next != .translate {calls=[]}
        if page != next{speaker.stopSpeaking(at:.immediate)}
        page=next
        if let pt=point{anchor=pt}
        else if !panel.isVisible {anchor=NSEvent.mouseLocation}
        let rect=(NSScreen.screens.first{$0.frame.contains(anchor)} ?? NSScreen.main)!.visibleFrame.insetBy(dx:9,dy:9)
        let w:CGFloat=336
        let h:CGFloat
        switch next {
        case .home:h=216
        case .scan:h=148
        case .games:h=403
        case .settings:h=402
        case .translate,.answer:h=(text.count>110 || (activeDialogue?.bodies.count ?? 0)>1 ? 412:324)
        case .compose:h=366
        case .result:h=286
        case .assistant:h=326
        }
        let frame=PopPolicy.place(at:anchor,size:CGSize(width:w,height:h),screen:rect,bar:false)
        panel.setFrame(frame,display:true)
        panel.level=regionSession ? .floating:.normal
        if regionSession {
            panel.orderFrontRegardless()
            if next != .answer || panel.isKeyWindow {panel.makeKey()}
        } else if next == .answer && panel.isVisible && !panel.isKeyWindow {
            // Don't take focus on a late AI reply.
            return
        } else {
            panel.makeKeyAndOrderFront(nil)
            if !NSApp.isActive {panel.orderFrontRegardless()}
        }
    }
    func reportVisible(_ stage:String) {
        let ticket=job
        DispatchQueue.main.asyncAfter(deadline:.now()+0.35){[weak self] in
            guard let self,self.job==ticket,self.regionSession else{return}
            let visible=self.panel.isVisible && self.panel.isOnActiveSpace && self.panel.occlusionState.contains(.visible)
            self.diagnose(stage+(visible ? "-visible":"-obscured"))
            if !visible && self.panel.isOnActiveSpace {self.panel.orderFrontRegardless()}
        }
    }
    func load(_ value:String,immediate:Bool=false,at point:CGPoint?=nil,region:Bool=false,discord:Bool=false,layout:OCRPage?=nil){
        guard !value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{home();error="선택한 글자가 없습니다.";return}
        guard value.utf8.count<=120000 else{home();error="선택한 내용이 너무 깁니다. 일부만 선택해 주세요.";return}
        writing=false;localPreview=""
        dialogue=immediate ? Dialogue.parse(value,discord:discord,layout:layout):nil
        modeHint=""
        text=dialogue?.text ?? value;result="";question="";context="";lastAnswer=nil;explanation=""
        (source,target)=activeDialogue?.direction(preferred:preferred) ?? ChatPlan.direction(text,preferred:preferred)
        show(immediate ? .translate:.home,at:point)
        if immediate {runTranslation(improve:region && autoChat && activeDialogue?.shouldUseAI==true)}
    }
    func restoreOriginal(){
        guard let raw=dialogue?.raw else{return}
        dialogue=nil;modeHint="";text=raw;lastAnswer=nil
        (source,target)=ChatPlan.direction(raw,preferred:preferred)
        show(.translate);runTranslation()
    }
    func stopImprovement() {
        guard autoWaiting else{return}
        job=UUID();cloudTask?.cancel();cloudTask=nil;autoWaiting=false
        modeHint="기본 번역 유지"
    }
    func afterLocal() {
        guard improveAfterLocal,autoChat,page == .translate else{return}
        improveAfterLocal=false
        let current=job
        // Allow SwiftUI to paint the local result before the keychain/network work.
        DispatchQueue.main.asyncAfter(deadline:.now()+0.06){[weak self] in
            guard let self,self.job==current,self.page == .translate,self.autoChat,!self.busy else{return}
            self.sendChat(automatic:true)
        }
    }
    func runTranslation(improve:Bool=false){
        if autoWaiting {stopImprovement();modeHint=""}
        job=UUID();improveAfterLocal=improve;localPreview=""
        if source==target{error="서로 다른 두 언어를 선택하세요.";return}
        let rows=activeDialogue?.bodies ?? [text]
        let keep=Set(protectedNames+Names.common)
        localRows=rows.map{line in
            if keep.contains(line) {return line}
            if target == .ko,rows.count>1,line.range(of:"[가-힣]",options:.regularExpression) != nil,
               line.range(of:"[A-Za-zぁ-ヿ]",options:.regularExpression)==nil {return line}
            return LocalChat.invitation(line,source:source,target:target,style:register,extra:protectedNames) ?? LocalChat.line(line,source:source,target:target,style:register)
        }
        calls=[]
        if localRows.allSatisfy({$0 != nil}) {
            result=localRows.compactMap{$0}.joined(separator:"\n")
            error="";busy=false;newJob=nil;copied=""
            if modeHint.isEmpty {modeHint="채팅 표현 · 무료"}
            if regionSession {reportVisible("translation")}
            if rows.count>1 {afterLocal()} else {improveAfterLocal=false}
            return
        }
        calls=register == .game && ((source == .en && target == .ko) || (source == .ko && target == .en)) && text.count<=500 ? GameChat.matches(text):[]
        if modeHint=="채팅 표현 · 무료" {modeHint=""}
        result="";error="";copied="";busy=true;newJob=UUID()
        let ticket=newJob
        DispatchQueue.main.asyncAfter(deadline:.now()+25){[weak self] in
            guard let self,self.newJob==ticket,self.panel.attachedSheet==nil else{return}
            self.busy=false;self.newJob=nil
            self.error="번역이 지연됐어요. 인식한 원문을 확인하고 다시 시도하세요."
            self.reportVisible("timeout");self.afterLocal()
        }
    }
    func translate(_ to:Lang?=nil){
        if text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty{return}
        (source,target)=ChatPlan.direction(text,preferred:preferred);if let to{target=to}
        if source==target {target=source == .ko ? preferred:.ko}
        show(.translate);runTranslation()
    }
    func translateSession(_ session:TranslationSession,id:UUID) async{
        guard id==newJob else{return}
        let original=text.trimmingCharacters(in:.whitespacesAndNewlines)
        do{
            try await session.prepareTranslation()
            guard id==newJob else{return}
            if let d=activeDialogue,d.bodies.count>1,d.bodies.count<=60 {
                let extra=protectedNames
                let refs=d.bodies.map{Names($0,extra:extra)}
                let inputs=d.bodies.enumerated().compactMap{index,line -> TranslationSession.Request? in
                    if localRows[index] != nil {return nil}
                    let cleaned=LocalChat.prepare(refs[index].masked,source:source,target:target,style:register)
                    return TranslationSession.Request(sourceText:cleaned,clientIdentifier:String(index))
                }
                let replies=try await session.translations(from:inputs)
                guard id==newJob else{return}
                var lines=d.bodies.enumerated().map{localRows[$0.offset] ?? $0.element}
                for response in replies {
                    if let key=response.clientIdentifier,let index=Int(key),lines.indices.contains(index){
                        if let restored=refs[index].restore(response.targetText) {
                            lines[index]=restored.replacingOccurrences(of:"\n",with:" ")
                        }else{modeHint="이름을 확인할 수 없는 줄은 원문으로 표시했어요."}
                    }
                }
                result=lines.joined(separator:"\n")
            }else{
                let ref=Names(original,extra:protectedNames)
                let r=try await session.translate(activeDialogue == nil ? ref.masked:LocalChat.prepare(ref.masked,source:source,target:target,style:register))
                guard id==newJob else{return}
                if let restored=ref.restore(r.targetText) {result=restored}
                else {result=original;modeHint="이름을 확인할 수 없어 원문을 표시했어요."}
            }
            diagnose("mac-translated")
        }catch{
            guard id==newJob else{return}
            self.error="번역을 완료하지 못했어요. 언어 팩과 번역 방향을 확인한 뒤 다시 시도하세요."
        }
        busy=false;newJob=nil
        if regionSession {
            panel.orderFrontRegardless()
            reportVisible(error.isEmpty ? "translation":"translation-error")
        }
        afterLocal()
    }
    func speak(_ s:String,_ l:Lang){
        if speaker.isSpeaking {speaker.stopSpeaking(at:.immediate);return}
        let item=AVSpeechUtterance(string:String(s.prefix(3000)))
        item.voice=AVSpeechSynthesisVoice(language:l.voice)
        guard item.voice != nil else{error="이 언어의 시스템 음성이 필요합니다.";return}
        item.rate=0.45;speaker.speak(item)
    }
    func copy(_ s:String,_ title:String="복사"){
        let board=NSPasteboard.general;board.clearContents()
        if board.setString(s,forType:.string){
            copied=title
            DispatchQueue.main.asyncAfter(deadline:.now()+1.5){[weak self] in self?.copied=""}
        }
    }
    func search(){
        guard text.count<=1500 else{home();error="검색할 부분을 1,500자 이내로 줄여 주세요.";return}
        var c=URLComponents(string:"https://www.google.com/search")!
        c.queryItems=[URLQueryItem(name:"q",value:text)]
        c.percentEncodedQuery=c.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        if let url=c.url{NSWorkspace.shared.open(url);hide()}
    }
    func output(_ name:String,_ value:String){label=name;result=value;show(.result)}
    func convert(){
        if let u=Utility.converted(text){output("단위 환산",u);return}
        guard let pair=Utility.currency(text) else{home();error="예시처럼 단위나 통화 코드를 붙여 주세요. 10 mi, $15, 1000 JPY";return}
        output("참고 환율","");busy=true;let id=job
        Task{
            do{let answer=try await FX.shared.quote(pair);guard job==id else{return}
                result=answer.0;rateDate=answer.1
            }catch{guard job==id else{return};self.error="환율표에 연결할 수 없습니다."}
            busy=false
        }
    }
    func spelling(){
        let s=String(text.prefix(5000)),ns=s as NSString,checker=NSSpellChecker.shared
        var i=0,issues=[String]()
        let lang=Lang.detect(s).voice.replacingOccurrences(of:"-",with:"_")
        guard checker.availableLanguages.contains(lang) || checker.availableLanguages.contains(String(lang.prefix(2))) else {output("맞춤법","이 언어의 맞춤법 사전을 찾지 못했어요.");return}
        let dict=checker.availableLanguages.contains(lang) ? lang:String(lang.prefix(2))
        while i<ns.length && issues.count<18 {
            let r=checker.checkSpelling(of:s,startingAt:i,language:dict,wrap:false,inSpellDocumentWithTag:0,wordCount:nil)
            if r.location==NSNotFound || NSMaxRange(r)<=i{break}
            let guesses=checker.guesses(forWordRange:r,in:s,language:dict,inSpellDocumentWithTag:0)?.prefix(3).joined(separator:", ") ?? ""
            issues.append(ns.substring(with:r)+" → "+(guesses.isEmpty ? "확인 필요":guesses));i=NSMaxRange(r)
        }
        output("맞춤법 · 최대 5,000자",issues.isEmpty ? "시스템 사전에서 오탈자를 찾지 못했어요.":issues.joined(separator:"\n"))
    }
    func assist(_ prompt:String=""){question=prompt;show(.assistant)}
    func handoff(){
        let prompt=question+"\n\n"+text
        copy(prompt,"AI")
        if let app=NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.openai.codex"){
            NSWorkspace.shared.openApplication(at:app,configuration:.init())
        }else if let url=URL(string:"https://chatgpt.com/"){NSWorkspace.shared.open(url)}
        hide()
    }
}
final class Floating:NSPanel{
    var cancel:(()->Void)?
    override var canBecomeKey:Bool{true}
    override var canBecomeMain:Bool{false}
    override func cancelOperation(_ sender:Any?){cancel?()}
}

extension Quick {
    #if PANEL_SMOKE_TEST
    private static let testStore=UserDefaults(suiteName:"QuickAction.panel."+UUID().uuidString)!
    var budget:MonthlyBudget {MonthlyBudget(store:Self.testStore)}
    #else
    var budget:MonthlyBudget {MonthlyBudget()}
    #endif
    var spent:Int {budget.tokens}
    var budgetSummary:String {"이달 예상 "+MonthlyBudget.usd(budget.used)+" / $10"}
    var validChat:Bool{!busy && !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && text.count<=2400 && context.count<=800 && source != target}
    func newConversation(){
        expiry?.invalidate();expiry=nil
        context="";thread=ThreadBuffer();lastAnswer=nil;clearCache()
    }
    func compose(){
        writing=false;autoDirection=true
        (source,target)=ChatPlan.direction(text,preferred:preferred)
        show(.compose)
    }
    func chooseTarget(_ lang:Lang){
        guard lang != .ko,!busy else{return}
        autoDirection=false;source = .ko;target=lang;preferred=lang
        if page == .translate {runTranslation()}
    }
    func writeMine(reply:Bool){
        // The visible conversation is the only implicit reference for a reply.
        let to=reply && source != .ko ? source:preferred
        let reference:String
        if reply,let d=activeDialogue {
            reference=zip(d.ids,d.bodies).suffix(6).map{"\($0) \($1)"}.joined(separator:"\n")
        }else{reference=reply ? text:""}
        if reply {text=""}
        context=String(reference.suffix(480))
        writing=true;autoDirection=false
        source = .ko;target=to == .ko ? .en:to
        dialogue=nil;modeHint="";result="";explanation="";lastAnswer=nil
        show(.compose)
    }
    func reply(){guard !result.isEmpty else{return};writeMine(reply:true)}
    func remember(_ input:String,_ output:String){
        guard ongoing else{return}
        thread.append(input,output,at:Date())
        expiry?.invalidate()
        expiry=Timer.scheduledTimer(withTimeInterval:600,repeats:false){[weak self] _ in
            Task{@MainActor in self?.thread=ThreadBuffer();self?.lastAnswer=nil;self?.ongoing=false}
        }
    }
    func fallback(_ reason:String) {
        autoWaiting=false;cloudTask=nil
        modeHint=reason+" · 기본 번역"
        diagnose("chat-mac-fallback")
        if page != .translate {show(.translate);runTranslation()}
    }
    func sendChat(automatic:Bool=false){
        guard validChat else{return}
        let prior=ongoing && !automatic && !writing ? thread.active(Date()):[]
        let plan=ChatPlan(source:source,target:target,style:register,model:engine,focus:text,
                          background:automatic ? "":context,turns:prior,speakerIDs:activeDialogue?.ids ?? [])
        localPreview=automatic ? result:""
        if automatic,let cache=autoCache,cache.expires>Date(),cache.plan==plan {
            result=cache.result.translation;explanation=cache.result.note
            billedText="재사용 · 0 토큰";modeHint="";show(.answer);return
        }
        if !automatic,let (sent,answer)=lastAnswer,sent==plan{
            result=answer.translation;explanation=answer.note;billedText="재사용 · 0 토큰";modeHint="";show(.answer);return
        }
        let ref=Names(plan.focus,extra:protectedNames)
        var requestPlan=plan
        requestPlan.focus=ref.masked
        guard requestPlan.focus.count<=2400 else {
            fallback("이름을 보존하려면 더 짧게 선택해 주세요");return
        }
        let month=budget
        guard let (limit,reservation)=try? requestPlan.budgeted(used:month.used) else{
            fallback("이번 달 $10 예산 부족");return
        }
        if !automatic {
            speaker.stopSpeaking(at:.immediate)
            result="";error="";busy=true
        }
        autoWaiting=automatic;billedText="";modeHint="";explanation=""
        let id=UUID();job=id
        cloudTask=Task{
            do {
                guard job==id,!Task.isCancelled else{return}
                let response=try await requestPlan.submit(cap:limit,beforeSend:{
                    try month.hold(reservation)
                })
                let cost=month.settle(reservation,response,model:plan.model)
                try Task.checkCancellation()
                guard job==id else{return}
                let raw=try response.answer(rows:plan.chatRows)
                guard let restored=ref.restore(raw.translation) else{throw ChatFailure("이름이 빠져 번역을 적용하지 않았어요.")}
                let answer=AIResult(translation:restored,note:ref.restore(raw.note,requireAll:false) ?? "")
                result=answer.translation;explanation=answer.note
                billedText=cost.map{MonthlyBudget.usd($0)} ?? "사용량 미확인"
                if automatic {
                    clearCache()
                    autoCache=(plan,answer,Date().addingTimeInterval(120))
                    cacheTimer=Timer.scheduledTimer(withTimeInterval:120,repeats:false){[weak self] _ in
                        Task{@MainActor in self?.clearCache()}
                    }
                }else if !writing {remember(plan.focus,answer.translation)}
                var cached=plan
                if !automatic && !writing {cached.turns=ongoing ? thread.active(Date()):[]}
                lastAnswer=(cached,answer)
                cloudTask=nil;show(.answer);diagnose("chat-translated");reportVisible("chat")
            }catch{
                guard job==id,!Task.isCancelled else{return}
                self.busy=false;self.cloudTask=nil
                if automatic {
                    fallback((error as? ChatFailure)?.message ?? "AI 연결 실패")
                }else{self.error=(error as? ChatFailure)?.message ?? "전송에 실패했어요. 연결을 확인하세요."}
            }
        }
    }
}
