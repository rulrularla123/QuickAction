import Foundation

// Speaker names and the unmodified OCR stay on this Mac. Only numbered
// speaker IDs and the selected message bodies are used for chat translation.
struct Dialogue: Equatable {
    let raw: String
    let bodies: [String]
    let names: [String]
    let ids: [Int]
    let chat: Bool
    var text: String { bodies.joined(separator:"\n") }
    var multiple: Bool { Set(ids.filter{$0 > 0}).count > 1 }
    var complex: Bool {
        if multiple || Self.hasSlang(text) {return true}
        return GameChat.matches(text).contains{call in
            let key=GameChat.words(call.english).joined(separator:" ")
            return ["jg no f","mid no f","top no f","adc no f","no f","peel for adc","jg diff","ff 15","brb","glhf","rez","omw","lfg","ty","np","gg wp","nt"].contains(key)
        }
    }
    func direction(preferred:Lang)->(Lang,Lang) {
        // One speaker can mix languages. Keep the target Korean when someone
        // else answered a foreign line, but do not flip a lone Korean user's "gg".
        if bodies.count>1 {
            for line in bodies.reversed() {
                let (language,to)=ChatPlan.direction(line,preferred:preferred)
                guard to == .ko else{continue}
                if language == .ja || line.range(of:#"[A-Za-z]{2,}\s+[A-Za-z]|[一-鿿]{2,}"#,options:.regularExpression) != nil {
                    return (language,.ko)
                }
                if multiple && line.range(of:#"[A-Za-z]{2,}"#,options:.regularExpression) != nil {
                    return (language,.ko)
                }
            }
        }
        return ChatPlan.direction(text,preferred:preferred)
    }
    var shouldUseAI: Bool {
        chat && complex && text.count <= 1200 && bodies.count <= 24 &&
        text.range(of:#"(?i)(https?://|www\.|[\w.+-]+@[\w.-]+\.\w+|(?:password|passcode|인증\s*번호|비밀번호|verification code|api[ _-]?key)\b|sk-[a-zA-Z0-9_-]{12,}|\b\d{6,}\b)"#,options:.regularExpression) == nil
    }
    static func hasSlang(_ s:String)->Bool {
        s.range(of:#"(?i)(?:\b(?:l+o+l+|lmao+|lmfao+|rofl|ngl|frfr|fr|smh|istg|lowkey|nahh*|bro|bruh+|yikes|copium|delulu|clutch|diff|inting|nt|mb|wp|gg|ggez|afk|glhf|wdym|wym|tbh|idk|imo|imho|wth|wtf|jk|jkjk|ikr|iykyk|sus|kekw|nvm|npc|ez|rip|skill issue|my bad|no shot|no cap|let (?:him|her|them|me) cook|cooked|that aged|what could go wrong|yeah right|sure buddy|totally calculated|nice (?:one|aim|try)|trust me|i'?m dead|i can explain|hold my beer)\b|/s(?:\s|$)|[💀😭🤣😂🤡🙃]|ㅋ{2,}|ㅎ{2,}|ㄹㅇ|ㅇㅈ|ㄱㄱ|ㅈㅈ|ㅈㅅ|ㄴㄴ|ㅅㄱ|ㄱㅊ|ㅇㅋ|ㄷㄷ|ㅁㅊ|ㅠ{2,}|노플|딸피|정글차이|미드차이|개웃|어쩔|뇌절|억까|레전드|실화냐|草{1,}|ｗ{2,})"#,options:.regularExpression) != nil
    }
    func display(_ value:String)->String {
        let parts=value.components(separatedBy:"\n")
        guard parts.count==names.count else{return value}
        return parts.enumerated().map{i,line in
            names[i].isEmpty || (i>0 && names[i-1]==names[i]) ? line : "\(names[i])  ·  \(line)"
        }.joined(separator:"\n")
    }
    static let edit = #"(?i)\s*[(（]\s*(?:수정\s*됨|edited|編集済み|編集済|已编辑|已編輯)\s*[)）]\s*$"#
    static let stamp = #"(?:오늘|어제|today(?:\s+at)?|yesterday(?:\s+at)?|昨日|今日|\d{1,4}[./-]\d{1,2}[./-]\d{1,4}(?:\s+at)?)?\s*(?:오전|오후|午前|午後)?\s*(?:[01]?\d|2[0-3])\s*[:：]\s*[0-5]\d(?:\s*[ap]\.?m\.?)?"#
    static let header = try! NSRegularExpression(pattern:
        #"(?i)^(.{1,48}?)\s+(?:(?:—|–|-|·|\|)\s*)?(?:\[\s*)?("# + stamp + #")\s*\]?(?:\s+(.+))?$"#)
    static let clock = try! NSRegularExpression(pattern: #"(?i)^\[?\s*"# + stamp + #"\s*\]?$"#)
    static let colon = try! NSRegularExpression(pattern: #"^(@?[\p{L}\p{N}_.-]{1,25})[:：]\s+(.+)$"#)
    static let excluded = Set(["at","by","until","from","meet","today","yesterday","tomorrow","오전","오후","오늘","어제","내일","예정","time","start","end","starts","password","username","name","date","note","error","warning","url","http","https","시간","제목","이름","내용"])
    private static func match(_ re:NSRegularExpression,_ s:String)->[String]? {
        guard let m=re.firstMatch(in:s,range:NSRange(s.startIndex...,in:s)) else{return nil}
        return (0..<m.numberOfRanges).map{i in Range(m.range(at:i),in:s).map{String(s[$0])} ?? ""}
    }
    static func joined(_ a:String,_ b:String,wrapped:Bool)->String? {
        guard a.count<1200,!a.isEmpty,!b.isEmpty,
              a.range(of:#"[.!?。？！…~]$"#,options:.regularExpression)==nil,
              b.range(of:#"^(?:[>•\-*#@]|https?://|\d+[.)]\s)"#,options:[.regularExpression,.caseInsensitive])==nil,
              !a.contains("://"),!b.contains("://") else{return nil}
        if a.range(of:#"[A-Za-z]{3,}-$"#,options:.regularExpression) != nil,
           b.first?.isLowercase==true {return String(a.dropLast())+b}
        let shortReaction = #"(?i)^(?:gg|lol|brb|ikr|ok|ty|nt|lmao|yes|no|yep|yeah|nah|nice|thanks|ㄱㄱ|ㅇㅋ|ㄴㄴ|ㅋㅋ+|ㅎㅎ+|草|了解|それな|www+)[?!！。]*$"#
        guard a.range(of:shortReaction,options:.regularExpression)==nil,
              b.range(of:shortReaction,options:.regularExpression)==nil else{return nil}
        let ja=a.range(of:"[ぁ-ヿ]",options:.regularExpression) != nil || b.range(of:"[ぁ-ヿ]",options:.regularExpression) != nil
        let glued=a.range(of:#"(?i)(?:[,，、]|\b(?:a|an|the|to|of|if|because|but|and|when|with|about|that|just|can|could|would|should|ask|tell|invite|gonna|wanna|didn't|don't|is|was|are|for|from|in|on|how|why|what|this|your|my|you|i|we)|(?:는데|해서|니까|하고|려고|지만|에서|을|를|은|는|으로|って|から|けど|ので|のに|とき|を|に|で|が|は|も))$"#,options:.regularExpression) != nil
        let continues=b.range(of:#"(?i)^(?:and|but|because|that|which|with|when|before|after|instead|unless|without|for|or|to)\b"#,options:.regularExpression) != nil
        let lower=b.first?.isLowercase==true
        guard glued || (a.count>=10 && continues) || (wrapped && a.count>=8 && (lower || ja || a.containsHangul)) ||
              (a.count>=38 && lower) else{return nil}
        if ja && !a.containsHangul && !b.containsHangul {return a+b}
        return a+" "+b
    }
    static func parse(_ raw:String,discord:Bool=false,layout:OCRPage?=nil)->Dialogue? {
        guard raw.utf8.count<=16000 else{return nil}
        var lines=raw.replacingOccurrences(of:"\r\n",with:"\n").components(separatedBy:.newlines).map{$0.trimmingCharacters(in:.whitespaces)}
        guard !lines.isEmpty,lines.count<=160,lines.allSatisfy({$0.count<=2400}) else{return nil}
        // Copied chat logs sometimes put the timestamp on its own line.
        for i in lines.indices.dropFirst().reversed() {
            if i+1<lines.count,match(clock,lines[i]) != nil,
               lines[i].range(of:#"(?i)today|yesterday|오늘|어제|午前|午後|오전|오후|[ap]m"#,options:.regularExpression) != nil,
               lines[i-1].range(of:#"^@?[\p{L}\p{N}_.-]{1,24}$"#,options:.regularExpression) != nil,
               !excluded.contains(lines[i-1].lowercased()) {
                lines[i-1]+=" "+lines[i];lines[i]=""
            }
        }
        let colonNames=Set(lines.compactMap{match(colon,$0)?[1]}.filter{!excluded.contains($0.lowercased())})
        var current="",names=[String](),messages=[String](),ids=[Int](),speakers=[String:Int]()
        var metadata=false,headerFound=false,edited=false,hard=true,reflowed=false
        func add(_ s:String){
            guard !s.isEmpty else{return}
            hard=false
            if !current.isEmpty && speakers[current]==nil {speakers[current]=speakers.count+1}
            messages.append(s);names.append(current);ids.append(speakers[current] ?? 0)
        }
        for (index,line) in lines.enumerated() {
            let s=line.replacingOccurrences(of:edit,with:"",options:.regularExpression)
            if s != line {metadata=true;edited=true}
            if s.isEmpty {hard=true;continue}
            if let x=match(header,s) {
                let name=x[1].replacingOccurrences(of:#"(?i)\s+(?:APP|BOT|봇|앱)$"#,with:"",options:.regularExpression)
                let looksLikeTimeInBody=name.range(of:#"(?i)(?:\b(?:at|by|from|until|around|before|after|starts?|ends?|meet|tomorrow|today|yesterday)|(?:오늘|내일|어제|오전|오후))$"#,options:.regularExpression) != nil
                let certain=x[2].range(of:#"(?i)[가-힣午昨日今]|today|yesterday|[ap]\.?m\.?|[./-]"#,options:.regularExpression) != nil || s.contains("—") || s.contains("[")
                let simple = !name.hasSuffix(":") && !name.contains(" ") && (discord || x[3].isEmpty && index+1<lines.count)
                if ((s.contains("—") && certain) || (!looksLikeTimeInBody && !excluded.contains(name.lowercased()) && (certain || simple))) &&
                    (x[3].isEmpty || discord || s.contains("—") || s.contains("[") || x[2].contains("오늘")) {
                    current=name;metadata=true;headerFound=true;hard=true;add(x[3]);continue
                }
            }
            if let x=match(colon,s), (discord || colonNames.count>=2),!excluded.contains(x[1].lowercased()) {
                metadata=true;current=x[1];add(x[2]);continue
            }
            if match(clock,s) != nil && (discord || headerFound || s.hasPrefix("[") || s.contains("오늘") || s.lowercased().contains("today")) {
                metadata=true;hard=true;continue
            }
            if !hard,let last=messages.last,layout?.separated.contains(index) != true,
               let joined=joined(last,s,wrapped:layout?.wrapped.contains(index)==true) {
                messages[messages.count-1]=joined
                reflowed=true
            }else{add(s)}
            if s != line {hard=true}
        }
        guard !messages.isEmpty,metadata || discord || reflowed else{return nil}
        return Dialogue(raw:raw,bodies:messages,names:names,ids:ids,chat:discord || headerFound || edited || (colonNames.count>=2 && (hasSlang(messages.joined(separator:" ")) || colonNames.allSatisfy{$0.first=="@"})))
    }
}

// Exact chat replies only. Never substitute a fragment of a longer sentence.
enum ShortReply {
    static let common:[String:(String,String)]=[
        "ㅇㅈ":("fr","それな"), "ㄹㅇ":("for real","マジで"), "ㄹㅇㅋㅋ":("fr lol","それなｗ"),
        "ㅇㅋ":("ok","おけ"),"ㄴㄴ":("nah","いやいや"),"ㅁㅊ":("that's wild","やば"),
        "ㄱㅊ":("all good","大丈夫だよ"),"ㅈㅅ":("my bad","ごめん"),"ㄳ":("ty","ありがと"),
        "나만 그럼?":("is it just me?","これ自分だけ？"),"실화냐":("no way","マジかよ"),
        "뭐임ㅋㅋ":("wait what lol","なにそれｗ"),"아니ㅋㅋ":("nah lol","いやｗ"),
        "장난임":("jk","冗談だよ"),"농담임":("jk","冗談だよ"),"내 말이":("ikr","それな")
    ]
    static let gaming:[String:(String,String)]=[
        "baron ㄱㄱ":("baron now","バロン行こう"),"ㄱㄱ":("let's go","いこう"),"ㄲㅂ":("nt","惜しい"),"ㅈㅈ":("gg","GG"),"ㅅㄱ":("ggs","おつ"),
        "정글 노플":("jg no flash","JGフラッシュなし"),"원딜 노플":("adc no flash","ADCフラッシュなし"),
        "미드 노플":("mid no flash","ミッドフラッシュなし"),"바론 ㄱㄱ":("baron now","バロン行こう"),
        "용 ㄱㄱ":("let's do drag","ドラゴン行こう"),"원딜 봐줘":("peel for adc pls","ADC守って"),
        "내가 던짐":("i threw, mb","自分が戦犯だ、ごめん"),"한판 더?":("one more?","もう一戦いく？")
    ]
    static func match(_ text:String,source:Lang,target:Lang,style:Register)->String? {
        guard source == .ko,style != .polite,target == .en || target == .ja else{return nil}
        let key=text.trimmingCharacters(in:.whitespacesAndNewlines)
        if key.count>=2 && key.allSatisfy({$0=="ㅋ"}) {return target == .en ? (key.count>4 ? "lmao":"lol") : "www"}
        if let hit=common[key] ?? (style == .game ? gaming[key]:nil) {return target == .en ? hit.0:hit.1}
        return nil
    }
}

private extension String {
    var containsHangul:Bool {range(of:"[가-힣]",options:.regularExpression) != nil}
}
