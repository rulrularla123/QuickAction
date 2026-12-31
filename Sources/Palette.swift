import SwiftUI
import Translation
import AVFoundation

extension Color {
    static let mintInk=Color(nsColor:NSColor(name:nil){a in
        a.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua ? NSColor(srgbRed:0.36,green:0.91,blue:0.78,alpha:1) : NSColor(srgbRed:0.01,green:0.42,blue:0.38,alpha:1)
    })
    static let recess=Color.primary.opacity(0.053)
}
struct Tap:View {
    let icon:String,name:String
    var primary=false
    var run:()->Void
    @State private var over=false
    var body:some View{
        Button(action:run){
            HStack(spacing:5){
                Image(systemName:icon).font(.system(size:13,weight:.semibold))
                if !name.isEmpty{Text(name).font(.system(size:12,weight:.medium)).lineLimit(1)}
            }.frame(maxWidth:.infinity,minHeight:29).contentShape(Rectangle())
                .foregroundStyle(primary ? Color.mintInk:Color.primary)
                .background(primary ? Color.mintInk.opacity(over ? 0.22:0.12):Color.primary.opacity(over ? 0.12:0.05),in:RoundedRectangle(cornerRadius:10))
        }.buttonStyle(.plain).onHover{over=$0}
    }
}
struct TranslateJob:View {
    @ObservedObject var q:Quick
    let id:UUID
    var body:some View{
        Color.clear.frame(width:1,height:1)
            .translationTask(source:Locale.Language(identifier:q.source.rawValue),target:Locale.Language(identifier:q.target.rawValue)){session in
                await q.translateSession(session,id:id)
            }
    }
}
struct Pronunciation:View {
    let language:Lang,text:String
    @State private var reading:Reading?
    var body:some View{
        VStack(alignment:.leading,spacing:5){
            if let r=reading {
                Text(r.sound).font(.system(size:13,weight:.medium)).foregroundStyle(Color.mintInk)
                Text(verbatim:r.notation).font(.system(size:12)).foregroundStyle(.secondary)
                if text.count>600 {Text("발음은 앞 600자까지만 표시합니다.").font(.caption2).foregroundStyle(.secondary)}
            }
        }.textSelection(.enabled).task(id:language.rawValue+String(text.prefix(600))){
            let t=text,l=language
            reading=nil
            let value=await Task.detached{Reading.get(t,l)}.value
            if !Task.isCancelled{reading=value}
        }
    }
}
struct Palette:View {
    @ObservedObject var q:Quick
    @State private var query=""
    @State private var category="전체"
    var empty:Bool {q.text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
    var title:String{
        switch q.page {
        case .home:return "QuickAction"
        case .scan:return "영역 번역"
        case .games:return "게임 표현"
        case .compose:return q.writing ? "내 말 번역":"AI 번역"
        case .translate:return q.autoWaiting ? "기본 번역 · AI 보완 중":"기본 번역"
        case .answer:return q.activeDialogue == nil ? q.register.rawValue+" 번역":"AI 문맥 번역"
        case .result:return q.label
        case .assistant:return "ChatGPT에 질문"
        case .settings:return "설정"
        }
    }
    func glyph(_ icon:String,_ title:String,_ action:@escaping()->Void)->some View {
        Button(action:action){Image(systemName:icon).font(.system(size:13,weight:.medium)).frame(width:23,height:23).contentShape(Rectangle())}
            .buttonStyle(.plain).help(title).accessibilityLabel(title)
    }
    var body:some View {
        Group {
                VStack(alignment:.leading,spacing:9){
                    header
                    if !q.error.isEmpty {Text(q.error).font(.system(size:11.5)).foregroundStyle(.orange).lineLimit(3).fixedSize(horizontal:false,vertical:true)}
                    switch q.page{
                    case .home:home
                    case .scan:
                        if q.busy {
                            VStack(spacing:8){
                                HStack {ProgressView().controlSize(.small);Text("선택한 영역에서 글자 읽는 중…").font(.callout)}
                                Text("첫 인식에는 시간이 조금 걸릴 수 있어요.").font(.caption).foregroundStyle(.secondary)
                            }
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                        } else {Tap(icon:"viewfinder",name:"영역 다시 지정",primary:true){q.capture()}}
                    case .games:games
                    case .translate,.answer:translation
                    case .compose:composer
                    case .settings:settings
                    case .result:result
                    case .assistant:assistant
                    }
                }.padding(13)
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            .background(Color(nsColor:.windowBackgroundColor).opacity(0.96))
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius:14,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Color.primary.opacity(0.12)))
            .tint(.mintInk).environment(\.locale,Locale(identifier:"ko_KR"))
            .background{if let id=q.newJob {TranslateJob(q:q,id:id).id(id)}}
    }
    var header:some View{
        HStack(spacing:6) {
            if q.page != .home {
                glyph("chevron.left","뒤로"){
                    if q.page == .answer || (q.page == .translate && q.writing) {q.show(.compose)}
                    else if q.page == .settings {q.show(q.lastPage)}
                    else{q.home()}
                }
            } else {
                Image(systemName:"bolt.fill").font(.system(size:13,weight:.bold)).foregroundStyle(.white)
                    .frame(width:23,height:23).background(LinearGradient(colors:[.teal,Color(red:0,green:0.45,blue:0.48)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:7))
            }
            Text(title).font(.system(size:15,weight:.bold,design:.rounded)).lineLimit(1)
            Spacer()
            if q.page == .home {
                glyph("gamecontroller","게임 표현 사전"){q.show(.games)}
                glyph("doc.on.clipboard","복사한 글이나 이미지 바로 번역"){q.paste()}
                glyph("viewfinder","영역 선택 후 바로 번역"){q.capture()}
            } else if q.page == .translate && q.regionSession {
                glyph("viewfinder","영역 다시 지정"){q.capture()}
            } else if q.page == .answer {
                Text(q.billedText).font(.caption).foregroundStyle(.secondary)
            }
            if q.page != .settings && q.page != .games && !q.busy {glyph("gearshape","설정"){q.settings()}}
            glyph("xmark","닫기"){q.hide()}
        }
    }
    func editor(_ label:String,_ hint:String,_ value:Binding<String>)->some View{
        ZStack(alignment:.topLeading){
            if value.wrappedValue.isEmpty {Text(hint).font(.system(size:13)).foregroundStyle(.secondary).padding(.top,8).padding(.leading,11).allowsHitTesting(false)}
            TextEditor(text:value).font(.system(size:14)).scrollContentBackground(.hidden)
                .padding(6).padding(.trailing,15).accessibilityLabel(label)
        }.background(Color.recess,in:RoundedRectangle(cornerRadius:10))
            .overlay(alignment:.topTrailing){if !value.wrappedValue.isEmpty{glyph("xmark.circle.fill",label+" 비우기"){value.wrappedValue=""}.foregroundStyle(.secondary).padding(2)}}
    }
    var more:some View{
        Menu {
            Button("복사"){q.copy(q.text)}
            Button("Google 검색"){q.search()}
            Button("핵심 문장 요약"){q.output("핵심 문장",Utility.summary(q.text))}
            Button("맞춤법"){q.spelling()}
            Button("환율 · 단위 환산"){q.convert()}
            Button("코드 정리"){q.output("코드 정리",Utility.tidy(q.text))}
            Button("ChatGPT에 질문"){q.assist(q.code ? "이 코드의 역할을 설명해 줘.":"")}
        }label:{Image(systemName:"ellipsis").frame(width:32,height:29)}
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().background(Color.recess,in:RoundedRectangle(cornerRadius:9)).help("더보기").accessibilityLabel("더보기")
    }
    var home:some View{
        VStack(alignment:.leading,spacing:9){
            editor("원문","번역할 글을 입력하거나 붙여넣으세요.",$q.text)
            HStack(spacing:6){
                Tap(icon:"character.bubble",name:"Mac 번역",primary:true){q.translate()}.disabled(empty)
                Tap(icon:"paperplane",name:"내 말 번역"){q.writeMine(reply:false)}
                glyph("sparkles","AI 번역"){q.compose()}
                more.disabled(empty)
            }
            HStack{
                if !q.shortcutIssue.isEmpty {Text(q.shortcutIssue).foregroundStyle(.orange)}
                else {Text(q.trigger == .off ? "메뉴 막대에서 영역 번역":q.trigger.rawValue+"  ·  화면 영역 번역")}
                Spacer()
                if !q.copied.isEmpty {Text("복사됨")}
            }.foregroundStyle(.secondary).font(.caption)
        }
    }
    func languageMenu(_ first:Bool)->some View {
        Menu {
            ForEach(Lang.allCases.filter{!q.writing || first || $0 != .ko}){l in
                Button(l.name){
                    q.autoDirection=false
                    if first {if l==q.target{q.target=q.source};q.source=l}
                    else {if l==q.source {q.source=q.target};q.target=l}
                    if q.source == .ko {q.preferred=q.target}
                    if q.page == .translate {q.runTranslation()}
                }
            }
        } label:{Text((first ? q.source:q.target).name).frame(maxWidth:.infinity)}
        .menuStyle(.borderlessButton).padding(.horizontal,10).frame(height:28)
        .background(Color.recess,in:RoundedRectangle(cornerRadius:8))
    }
    var direction:some View{
        HStack(spacing:6){
            if q.writing {
                Text("한국어").font(.caption.weight(.medium))
                Image(systemName:"arrow.right").font(.caption2).foregroundStyle(.secondary)
                ForEach([Lang.en,Lang.ja]){lang in
                    Button(lang.name){q.chooseTarget(lang)}
                        .buttonStyle(.plain).font(.system(size:12,weight:.semibold))
                        .foregroundStyle(q.target==lang ? Color.mintInk:Color.primary)
                        .padding(.horizontal,9).frame(height:28)
                        .background(q.target==lang ? Color.mintInk.opacity(0.14):Color.recess,in:RoundedRectangle(cornerRadius:8))
                }
                Menu {
                    ForEach(Lang.allCases.filter{![Lang.ko,.en,.ja].contains($0)}){lang in
                        Button(lang.name){q.chooseTarget(lang)}
                    }
                }label:{Text([Lang.en,.ja].contains(q.target) ? "기타":q.target.name).font(.caption)}
                .menuStyle(.borderlessButton).frame(maxWidth:.infinity)
            }else {
                languageMenu(true)
                glyph("arrow.left.arrow.right","번역 방향 바꾸기"){
                    q.autoDirection=false
                    let s=q.source;q.source=q.target;q.target=s
                    if q.page == .translate,!q.result.isEmpty {q.text=q.result;q.runTranslation()}
                }.disabled(q.page == .translate && q.result.isEmpty)
                languageMenu(false)
            }
        }.disabled(q.busy)
    }
    var composer:some View{
        VStack(alignment:.leading,spacing:8){
            direction
            Picker("말투",selection:$q.register){
                ForEach(Register.allCases){mode in Text(mode.rawValue).tag(mode)}
            }.pickerStyle(.segmented).labelsHidden()
            ScrollView {
                VStack(alignment:.leading,spacing:7){
                    editor("번역할 메시지",q.writing ? "보낼 말을 한국어로 입력하세요":"메시지 입력",$q.text).frame(height:64)
                        .onChange(of:q.text){_,s in
                            if q.autoDirection && !s.isEmpty {(q.source,q.target)=ChatPlan.direction(s,preferred:q.preferred)}
                        }
                    TextField(q.writing ? "참고할 대화 · 상황 (선택)":q.register == .game ? "게임명 · 상황 · 앞뒤 대화 (선택)":"상대와의 관계 · 앞뒤 대화 (선택)",text:$q.context,axis:.vertical)
                        .textFieldStyle(.roundedBorder).lineLimit(1...4).accessibilityLabel("추가 문맥")
                    if q.writing {
                        Text(q.context.isEmpty ? "한국어로 쓰면 선택한 언어로 옮겨요.":"위 문맥은 뜻을 파악할 때만 사용해요.").font(.caption).foregroundStyle(.secondary)
                    } else { HStack {
                        Toggle("대화 이어가기",isOn:$q.ongoing).toggleStyle(.switch).controlSize(.small).onChange(of:q.ongoing){_,on in
                            if !on {q.thread=ThreadBuffer();q.lastAnswer=nil}
                        }
                        Spacer()
                        if q.ongoing {Button("새 대화"){q.newConversation()}.controlSize(.small)}
                    }.font(.caption)
                    if q.ongoing {
                        if q.thread.turns.isEmpty {Text("다음 번역부터 최근 3건을 10분 동안 함께 전송해요.").font(.caption).foregroundStyle(.secondary)}
                        else {
                            DisclosureGroup("함께 보낼 대화 \(q.thread.turns.count)건"){
                                ForEach(Array(q.thread.turns.enumerated()),id:\.offset){ pair in
                                    Text(verbatim:pair.element.original+"\n"+pair.element.translation).font(.caption).frame(maxWidth:.infinity,alignment:.leading)
                                    Divider()
                                }
                            }.font(.caption)
                        }
                    }
                    }
                    if q.text.count>2400 || q.context.count>800 {Text("원문은 2,400자, 문맥은 800자까지 가능해요.").foregroundStyle(.orange).font(.caption)}
                }.padding(.horizontal,2)
            }
            Text("OpenAI · \(q.engine.name) · 원문과 지정한 문맥 전송").font(.system(size:11)).foregroundStyle(.secondary)
            HStack(spacing:6){
                Button("Mac 무료"){q.show(.translate);q.runTranslation()}.buttonStyle(.plain).font(.caption).disabled(empty)
                Spacer()
                Button {q.sendChat()} label:{
                    Label("AI 번역 실행 · 유료",systemImage:"sparkles").font(.system(size:12,weight:.semibold)).frame(height:20)
                }.buttonStyle(.borderedProminent).tint(Color(red:0.0,green:0.48,blue:0.41)).disabled(!q.validChat)
            }
        }.disabled(q.busy)
        .overlay{if q.busy{ProgressView("번역 중…").controlSize(.small).padding(15).background(.regularMaterial,in:RoundedRectangle(cornerRadius:11))}}
    }
    func languageBlock(_ s:String,_ l:Lang,_ label:String)->some View{
        VStack(alignment:.leading,spacing:4){
            HStack(spacing:5){
                Text(l.name).font(.caption.weight(.semibold)).foregroundStyle(label=="원문" ? Color.secondary:Color.mintInk)
                Spacer()
                if label=="원문" && q.page == .translate {glyph("pencil","원문 수정"){q.home()}}
                glyph("speaker.wave.2","\(l.name) 듣기"){q.speak(s,l)}
                glyph(q.copied==label ? "checkmark":"doc.on.doc","\(label) 복사"){q.copy(s,label)}
            }
            Text(verbatim:q.activeDialogue?.display(s) ?? s).font(.system(size:label=="원문" ? 13:16,weight:label=="원문" ? .regular:.semibold)).lineSpacing(2).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
            if l == .ja || l == .en {Pronunciation(language:l,text:s)}
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func callRow(_ call:GameCall,toEnglish:Bool)->some View {
        HStack(alignment:.top,spacing:6){
            VStack(alignment:.leading,spacing:3){
                HStack(spacing:6){
                    Text(call.group).font(.system(size:10,weight:.semibold)).foregroundStyle(Color.mintInk)
                    Text(verbatim:call.english).font(.system(size:14,weight:.semibold))
                }
                Text(verbatim:call.korean).font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
                if !call.note.isEmpty {
                    Text(verbatim:call.note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
            }.textSelection(.enabled)
            Spacer(minLength:1)
            let name="game-\(call.id)"
            glyph(q.copied==name ? "checkmark":"doc.on.doc",toEnglish ? "영어 표현 복사":"한국어 뜻 복사"){
                q.copy(toEnglish ? call.english:call.korean,name)
            }
        }.padding(8).background(Color.mintInk.opacity(0.07),in:RoundedRectangle(cornerRadius:9))
    }
    var games:some View {
        VStack(spacing:7){
            TextField("영어 또는 한국어로 검색",text:$query).textFieldStyle(.roundedBorder)
            ScrollView(.horizontal,showsIndicators:false){
                HStack(spacing:4){
                    ForEach(["전체","대화","교전","FPS","롤","파티","채팅"],id:\.self){group in
                        Button(group){category=group}
                            .font(.system(size:11,weight:category==group ? .bold:.regular)).buttonStyle(.plain)
                            .padding(.vertical,5).padding(.horizontal,6)
                            .background(category==group ? Color.mintInk.opacity(0.19):Color.recess,in:Capsule())
                    }
                }
            }
            let rows=GameChat.search(query,group:category)
            HStack{
                Text("\(rows.count)개 · 복사 버튼으로 영어 콜 복사").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if !query.isEmpty {Button("지우기"){query=""}.controlSize(.small)}
            }
            ScrollView{
                LazyVStack(alignment:.leading,spacing:5){
                    if rows.isEmpty {Text("다른 단어나 분류로 찾아보세요.").foregroundStyle(.secondary)}
                    ForEach(rows){call in callRow(call,toEnglish:true)}
                }
            }.id(category+":"+query)
        }
    }
    var translation:some View{
        VStack(spacing:8){
            if q.page == .translate {direction}
            ScrollView {
                VStack(alignment:.leading,spacing:7){
                    if !q.modeHint.isEmpty {Text(q.modeHint).font(.caption).foregroundStyle(.secondary)}
                    if q.busy {ProgressView(q.autoWaiting ? "대화의 맥락을 읽는 중…":"Mac에서 번역 중…").controlSize(.small).padding()}
                    else if !q.result.isEmpty {languageBlock(q.result,q.target,"번역문")}
                    else {Button("다시 시도"){q.runTranslation()}}
                    if q.page == .translate && !q.calls.isEmpty {
                        Text("게임에서는").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        ForEach(q.calls){call in callRow(call,toEnglish:q.target == .en)}
                    }
                    if q.page == .answer && !q.localPreview.isEmpty && q.localPreview != q.result {
                        DisclosureGroup("기본 번역 보기"){
                            Text(verbatim:q.activeDialogue?.display(q.localPreview) ?? q.localPreview).textSelection(.enabled)
                        }.font(.caption)
                    }
                    if q.page == .answer && !q.explanation.isEmpty {
                        Text(verbatim:q.explanation).font(.system(size:12)).textSelection(.enabled).padding(8)
                            .frame(maxWidth:.infinity,alignment:.leading).background(Color.mintInk.opacity(0.08),in:RoundedRectangle(cornerRadius:8))
                    }
                    Divider()
                    languageBlock(q.text,q.source,"원문")
                    if let d=q.activeDialogue,d.raw != d.text {
                        DisclosureGroup("인식 원본 보기") {
                            VStack(alignment:.leading,spacing:5){
                                Text(verbatim:d.raw).textSelection(.enabled)
                                Button("원본 그대로 Mac 번역"){q.restoreOriginal()}.disabled(q.busy)
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal,3)
            }
            HStack(spacing:6){
                if q.page == .translate && !q.busy && !q.result.isEmpty && q.target == .ko {
                    Button("답장"){q.reply()}.buttonStyle(.plain).font(.system(size:12,weight:.semibold)).frame(width:42,height:29).background(Color.recess,in:RoundedRectangle(cornerRadius:9))
                }
                if q.page == .answer {
                    if q.source == .ko {
                        Tap(icon:"pencil",name:"수정 · 언어"){q.show(.compose)}
                    }else{
                        Tap(icon:"arrowshape.turn.up.left",name:"답장"){q.reply()}.help("이번 번역의 원문을 참고해 한국어로 답장을 작성합니다.")
                    }
                }else {
                    if q.autoWaiting {
                        Tap(icon:"stop.circle",name:"기본 유지"){q.stopImprovement()}
                    } else {
                        Tap(icon:"sparkles",name:"AI로 다시 번역"){q.show(.compose)}
                    }
                }
                Tap(icon:"doc.on.doc",name:q.copied=="번역문" ? "복사됨":"번역문 복사",primary:true){q.copy(q.result,"번역문")}.disabled(q.result.isEmpty)
            }
        }
    }
    var result:some View{
        VStack(spacing:12){
            if q.busy {ProgressView("처리 중…").controlSize(.small)}
            ScrollView{
                Text(verbatim:q.result).font(.system(size:15,design:q.label=="코드 정리" ? .monospaced:.default)).lineSpacing(4).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(13)
            }.background(Color.recess,in:RoundedRectangle(cornerRadius:12))
            if let date=q.rateDate{
                HStack{Text(date.formatted(date:.abbreviated,time:.shortened));Spacer();Link("Rates by ExchangeRate-API",destination:URL(string:"https://www.exchangerate-api.com/")!)}.font(.caption)
            }
            HStack{
                Tap(icon:"pencil",name:"결과 편집"){q.load(q.result)}
                Tap(icon:"doc.on.doc",name:q.copied=="복사" ? "복사됨":"복사",primary:true){q.copy(q.result)}
            }.disabled(q.result.isEmpty)
        }
    }
    var assistant:some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                ForEach(["요약","코드 설명","오류 분석"],id:\.self){item in
                    Button(item){q.question=item=="요약" ? "다음 글의 핵심을 한국어로 요약해 줘.":item=="오류 분석" ? "다음 코드의 오류 원인과 수정 방법을 한국어로 알려 줘.":"다음 코드의 역할을 한국어로 설명해 줘."}
                }
            }
            TextField("어떤 점이 궁금하세요?",text:$q.question,axis:.vertical).lineLimit(2...5).textFieldStyle(.roundedBorder)
            ScrollView{Text(verbatim:q.text).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(12)}.background(Color.recess,in:RoundedRectangle(cornerRadius:10))
            Text("질문과 선택한 글을 클립보드에 복사합니다. ChatGPT에 붙여넣은 뒤 직접 전송하세요.").font(.caption).foregroundStyle(.secondary)
            Tap(icon:"arrow.up.right",name:"질문 복사 후 ChatGPT 열기",primary:true){q.handoff()}.disabled(q.question.isEmpty)
        }
    }
    @ViewBuilder var settings:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:10){
                Picker("바로 번역",selection:Binding(get:{q.trigger},set:{q.changeShortcut($0)})){
                    ForEach(Trigger.allCases,id:\.self){t in Text(t.rawValue).tag(t)}
                }.controlSize(.small)
                Text("단축키를 누르고 화면에서 글자가 있는 부분을 드래그하세요. 번역창은 Esc나 닫기 버튼으로 닫습니다.").fixedSize(horizontal:false,vertical:true)
                if !q.shortcutIssue.isEmpty {
                    Text(q.shortcutIssue).foregroundStyle(.orange)
                    Button("단축키 다시 연결"){q.registerShortcut()}
                }
                HStack {
                    if q.canReadRegion {Label("영역 인식 허용됨",systemImage:"checkmark.circle").foregroundStyle(Color.mintInk)}
                    else {Button("화면 기록 허용"){q.requestRegionPermission()}}
                }.font(.caption).controlSize(.small)
                if !q.canReadRegion {
                    HStack{
                        Button("권한 다시 확인"){
                            q.refreshPermissions()
                            if q.canReadRegion {q.error=""}
                        }
                        Spacer()
                        Button("클립보드 번역"){q.paste()}
                    }.controlSize(.small)
                }
                Divider()
                Picker("기본 말투",selection:$q.register){
                    ForEach(Register.allCases){style in Text(style.rawValue).tag(style)}
                }.pickerStyle(.segmented)
                Text("원문을 유지할 이름").font(.caption.weight(.medium))
                TextField("닉네임, 사람, 게임, 서비스 이름",text:$q.savedNames,axis:.vertical)
                    .textFieldStyle(.roundedBorder).lineLimit(1...4)
                Text("쉼표로 구분하세요. 화면에서 이름을 읽고 번역할 때 참고하며 목록은 이 Mac에만 저장합니다.").font(.caption).fixedSize(horizontal:false,vertical:true)
                Toggle("채팅 문맥 자동 AI · 유료",isOn:$q.autoChat).toggleStyle(.switch).controlSize(.small)
                Text(q.budgetSummary).font(.callout.weight(.medium)).monospacedDigit()
                ProgressView(value:min(1,Double(q.budget.used)/Double(MonthlyBudget.limit)))
                Text("자동·수동 AI 합산 · 매월 1일 갱신 · 크레딧 적용 전 추정액").font(.caption).foregroundStyle(.secondary)
                Text("직접 지정한 영역에서 여러 화자나 드립·약어가 감지되면 대사를 OpenAI로 보냅니다. 인식된 이름표와 시간은 제외합니다. 기본 번역을 먼저 보여 주며 예산이 부족하면 기본 번역만 사용합니다.").font(.caption).fixedSize(horizontal:false,vertical:true)
                Picker("AI 번역",selection:$q.engine){ForEach(Engine.allCases){e in Text(e.name).tag(e)}}.controlSize(.small)
                Text("SideBrief 키체인 키 사용 · 이달 \(q.spent) 토큰").font(.caption).foregroundStyle(.secondary)
                Text("수동 AI의 대화 이어가기는 최근 3건의 원문과 번역을 각각 끝 320자까지 메모리에 10분간 보관합니다.").font(.caption).fixedSize(horizontal:false,vertical:true)
                if q.ongoing {Button("이전 대화 지우기"){q.newConversation()}}
                Divider()
                Text("클릭과 드래그는 상시 감지하지 않습니다.").font(.caption)
            }.padding(3)
        }
        HStack {Text("QuickAction 1.7").foregroundStyle(.secondary);Spacer();Button("앱 종료"){q.quit()}}.font(.caption)
    }
}
#if !PANEL_SMOKE_TEST
@main enum QuickAction {
    @MainActor static func main(){
        let app=NSApplication.shared,delegate=Quick()
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}

#endif
