import Foundation

// Whole phrases only. Never replace an ambiguous substring in ordinary prose.
enum LocalChat {
    static let common:[String:(String,String)] = [
        "나 잠깐 물 좀":("brb, grabbing water","ちょっと水取ってくる"),
        "마이크 꺼져 있어":("you're muted","マイクミュートになってるよ"),
        "소리 안 들려":("I can't hear anything","音が聞こえない"),
        "네 목소리 안 들려":("I can't hear you","声が聞こえないよ"),
        "먼저 해":("you go first","先にどうぞ"),
        "잠깐만":("one sec","ちょっと待って"),"잠만":("sec","ちょい待って"),
        "ㅈㅁ":("sec","ちょい待って"),"금방 올게":("brb","すぐ戻るね"),
        "다녀왔어":("I'm back","ただいま"),"가는 중":("on my way","今向かってる"),
        "지금 감":("omw","今行く"),"나도":("same","自分も"),
        "인정":("fr","それな"),"ㄹㅇ?":("fr?","マジで？"),
        "고마워":("thanks","ありがと"),"ㄱㅅ":("ty","ありがと"),
        "미안":("sorry","ごめん"),"괜찮아":("no worries","大丈夫だよ"),
        "신경 쓰지 마":("don't worry about it","気にしないで"),
        "장난이야":("just kidding","冗談だよ"),"농담이야":("just kidding","冗談だよ"),
        "뭔 소리야?":("wdym?","どういうこと？"),"뭐야 이거":("what's this","なにこれ"),
        "몰라":("idk","わかんない"),"나도 몰라":("idk either","自分もわかんない"),
        "개웃겨":("lmao","めっちゃ笑った"),"아 개웃겨":("lmaooo","めっちゃ笑った"),
        "실화냐?":("are you for real?","マジかよ？"),"내가 잘못 봤어":("I misread that","見間違えた"),
        "잘 자":("gn","おやすみ"),"이따 봐":("see ya later","またあとで"),
        "나 먼저 갈게":("I'm heading out","先に抜けるね"),"나 가야 돼":("gotta go","もう行かなきゃ"),
        "렉 걸려":("I'm lagging","ラグってる"),"렉걸려":("I'm lagging","ラグってる"),
        "내 화면에선 맞았는데":("that hit on my screen","こっちじゃ当たってたけど"),
        "한 명 딸피":("one's low","一人ミリ"),"무리하지 마":("don't force it","無理しないで"),
        "나만 튕김?":("did anyone else DC?","落ちたの自分だけ？"),
        "아슬아슬했다":("that was close","ギリギリだった"),
        "다음 판에 낄게":("I'll join next round","次の試合から入るね"),
        "한 판 더?":("one more?","もう一戦いく？"),"한 판 더 하자":("let's run it back","もう一戦やろう"),
        "막판":("last game","ラストで"),"이게 막판":("last one for me","これでラスト"),
        "내 실수":("my bad","自分のミスだ"),"나이스":("nice","ナイス"),"아깝다":("so close","惜しい"),
        "아직 ㄴㄴ":("not yet","まだだよ"),"무리 ㄴㄴ":("don't force it","無理しないで"),
        "나 커버 좀":("cover me pls","カバーお願い"),"좀 빼자":("let's back off","一旦引こう"),
        "같이 가자":("let's go together","一緒に行こう"),"준비됐어?":("u ready?","準備できた？"),
        "궁 없음":("no ult","ウルトない"),"궁 있어?":("got ult?","ウルトある？"),
        "힐 좀":("heal me pls","ヒールお願い"),"딸피":("one hp","ミリ"),
        "ㄲㅂ":("so close","惜しい"),"ㄱㄱ":("let's go","いこう"),"ㅅㄱ":("ggs","おつ"),
        "ㅈㅈ":("gg","GG"),"한판 더?":("one more?","もう一戦いく？"),
    ]
    static let game:[String:(String,String)] = [
        "탑 노플":("top no flash","トップフラッシュなし"),"서폿 노플":("sup no flash","サポフラッシュなし"),
        "점멸 없음":("no flash","フラッシュなし"),"정글 노플 원딜 봐줘":("jg no flash, peel for adc pls","JGフラッシュなし、ADC守って"),
    ]
    static let incoming:[String:String] = [
        "gg":"수고했어","ggwp":"다들 잘했어, 수고했어","gg wp":"다들 잘했어, 수고했어","nt":"아깝다, 잘했어",
        "brb, grabbing water":"물 좀 가져올게","ちょっと水取ってくる":"잠깐 물 좀 가져올게",
        "i'm lagging":"렉 걸려","im lagging":"렉 걸려","ラグってる":"렉 걸려",
        "that hit on my screen":"내 화면에선 맞았는데","こっちじゃ当たってたけど":"내 화면에선 맞았는데",
        "一人ミリ":"한 명 딸피","無理しないで":"무리하지 마","先にどうぞ":"먼저 해",
        "落ちたの自分だけ?":"나만 튕김?","did anyone else dc?":"또 튕긴 사람 있어?",
        "you're muted":"마이크 꺼져 있어","your mic is muted":"마이크 꺼져 있어","マイクミュートになってるよ":"마이크 꺼져 있어",
        "i can't hear you":"네 목소리 안 들려","声が聞こえないよ":"목소리 안 들려","音が聞こえない":"소리가 안 들려",
        "めっちゃ笑った":"진짜 웃겼어","了解です":"알겠어요","that was close":"아슬아슬했다","ギリギリだった":"아슬아슬했다",
        "i'll join next round":"다음 판에 낄게","次の試合から入るね":"다음 판에 낄게",
        "idk":"몰라","idk either":"나도 몰라","ikr":"내 말이","fr":"ㄹㅇ","fr?":"진짜?",
        "wdym":"무슨 말이야?","wdym?":"무슨 말이야?","wym":"뭔 소리야?","jk":"농담이야",
        "just kidding":"장난이야","brb":"잠깐 갔다 올게","omw":"가는 중","nvm":"아 됐어",
        "ngl":"솔직히 말해서","same":"나도","lmao":"아 개웃겨ㅋㅋ","lol":"ㅋㅋ","lmfao":"아 미치겠다ㅋㅋ",
        "ty":"고마워","tysm":"진짜 고마워","np":"별거 아냐","dw":"걱정 마","all good":"괜찮아",
        "my bad":"내 실수야","mb":"내 실수야","gtg":"나 가야 돼","gn":"잘 자",
        "that aged well":"말 끝나기 무섭게 저러네","let him cook":"일단 쟤 하는 거 지켜보자",
        "それな":"내 말이","わかる":"인정","まじで":"진짜로","マジで":"진짜로",
        "マジで?":"진짜?","草":"ㅋㅋ","大草原":"ㅋㅋㅋㅋㅋ","草生える":"아 웃겨ㅋㅋ",
        "おつ":"수고했어","おつかれ":"수고했어","お疲れ様":"수고했어","お疲れ様です":"수고하셨어요",
        "おけ":"오케이","りょ":"ㅇㅋ","了解":"알겠어","どんまい":"괜찮아, 다음에 잘하면 돼",
        "ドンマイ":"괜찮아, 다음에 잘하면 돼","惜しい":"아깝다","ナイス":"나이스",
        "もう一戦いく?":"한 판 더 할래?","もう一回":"한 번 더","あと一人":"한 명 남았어",
        "ちょい待って":"잠만","ちょっと待って":"잠깐만","今行く":"지금 갈게","すぐ戻る":"금방 올게",
        "ただいま":"나 왔어","おかえり":"어서 와","ごめん":"미안","大丈夫だよ":"괜찮아",
        "気にしないで":"신경 쓰지 마","どういうこと?":"무슨 말이야?","うそでしょ":"설마",
        "冗談だよ":"농담이야","おやすみ":"잘 자","またね":"또 봐"
    ]
    static func key(_ s:String)->String {
        s.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of:"’",with:"'")
            .replacingOccurrences(of:"？",with:"?").replacingOccurrences(of:"！",with:"!")
            .replacingOccurrences(of:#"\s+"#,with:" ",options:.regularExpression)
    }
    // Split off only terminal reactions. Keep questions in the first lookup
    // ("fr?" is not "fr"), and never peel a w from the end of an English word.
    static func splitTone(_ text:String)->(body:String,tail:String) {
        var core=text
        while let last=core.last {
            let emoji=last.unicodeScalars.contains{$0.properties.isEmojiPresentation || $0.value==0xFE0F}
            if last.isWhitespace || "!?！？…。~～.😂😭🤣💀".contains(last) || emoji {core.removeLast()}
            else {break}
        }
        return (core,String(text.dropFirst(core.count)))
    }
    static func isJapanese(_ value:String)->Bool {
        let k=splitTone(key(value)).body
        return (incoming[k] != nil && !k.allSatisfy{$0.isASCII}) ||
            k.range(of:#"^[wｗ]{2,}$"#,options:.regularExpression) != nil
    }
    static func exact(_ s:String,source:Lang,target:Lang,style:Register)->String? {
        guard style != .polite,s.count<=100 else{return nil}
        let k=key(s)
        if let match=bare(k,source:source,target:target,style:style){return match}
        let (body,tail)=splitTone(k)
        guard !body.isEmpty,!tail.isEmpty else{return nil}
        let candidate=tail.hasPrefix("?") ? bare(body+"?",source:source,target:target,style:style):nil
        guard var translation=candidate ?? bare(body,source:source,target:target,style:style) else{return nil}
        if tail.hasPrefix("?") && (translation.hasSuffix("?") || translation.hasSuffix("？")) {translation.removeLast()}
        let ending=target == .ja ? tail.replacingOccurrences(of:"?",with:"？").replacingOccurrences(of:"!",with:"！"):tail
        return translation+ending
    }
    private static func bare(_ k:String,source:Lang,target:Lang,style:Register)->String? {
        if source == .ko,target == .en || target == .ja {
            if let hit=ShortReply.match(k,source:source,target:target,style:style){return hit}
            if let pair=common[k] ?? (style == .game ? game[k]:nil){return target == .en ? pair.0:pair.1}
            if let tail=k.range(of:#"\s*ㅋ{2,}$"#,options:.regularExpression),tail.lowerBound>k.startIndex,
               let stem=exact(String(k[..<tail.lowerBound]),source:source,target:target,style:style){
                return stem + (target == .ja ? "ｗ":" lol")
            }
        }
        if target == .ko,source == .en || source == .ja {
            if let hit=incoming[k]{return hit}
            if k.range(of:#"^[wｗ]{2,}$"#,options:.regularExpression) != nil {return "ㅋㅋㅋ"}
            if let tail=k.range(of:#"(?:\s+(?:lol|lmao)|\s*[ㅋㅎ]{2,}|(?<=[ぁ-ヿ一-鿿])\s*[wｗ]+|[wｗ]{2,})$"#,options:.regularExpression),
               let stem=exact(String(k[..<tail.lowerBound]),source:source,target:target,style:style){
                return stem.hasSuffix("ㅋㅋ") ? stem:stem+"ㅋㅋ"
            }
            if style == .game, k.range(of:#"^[a-z0-9' ]+\??$"#,options:.regularExpression) != nil {
                let words=GameChat.words(k).joined(separator:" ")
                for suffix in [" pls"," plz"," please"] where words.hasSuffix(suffix) {
                    let stem=String(words.dropLast(suffix.count))
                    if let hits=GameChat.index[stem],hits.count==1,let hit=hits.first,
                       stem.contains(" "),!hit.english.hasSuffix("?"){return hit.korean}
                }
                if let candidates=GameChat.index[words], candidates.count==1,let hit=candidates.first,
                   (words.contains(" ") || ["gg","nt","wp","gj","ns","glhf","ggwp","afk","rdy","sry","g2g","ff15","ggs"].contains(words)),
                   k.hasSuffix("?")==hit.english.hasSuffix("?") {return hit.korean}
            }
        }
        return nil
    }
    // Only match a complete invitation with known names. Do not infer
    // that an arbitrary word following "on" or preceding で is a platform.
    static func invitation(_ value:String,source:Lang,target:Lang,style:Register,extra:[String])->String? {
        guard style != .polite,value.count<=160,
              value.contains("一緒に") || value.contains("같이") || value.localizedCaseInsensitiveContains("join us on") else{return nil}
        let names=Names(value,extra:extra)
        guard names.originals.count==2 else{return nil}
        let (body,tail)=splitTone(names.masked)
        let a=names.originals[0], b=names.originals[1]
        if source == .ja,target == .ko,["QZ0XQで一緒にQZ1XQをやろう","QZ0XQで一緒にQZ1XQやろう","QZ0XQで一緒にQZ1XQしよう"].contains(body.replacingOccurrences(of:" ",with:"")) {
            return "\(a)에서 같이 \(b) 하자"+tail.replacingOccurrences(of:"！",with:"!")
        }
        if source == .en,target == .ko,body.lowercased()=="i was going to ask qz0xq to join us on qz1xq" {
            return "\(a)한테 \(b)에서 우리랑 같이 하자고 하려던 참이었어"+tail
        }
        if source == .ko,["QZ0XQ에서같이QZ1XQ하자","QZ0XQ에서같이QZ1XQ할래"].contains(body.replacingOccurrences(of:" ",with:"")) {
            let ask=body.hasSuffix("할래")
            let end=ask && !tail.contains("?") && !tail.contains("？") ? "?"+tail:tail
            if target == .en {return (ask ? "Wanna play \(b) together on \(a)":"Let's play \(b) together on \(a)")+end}
            if target == .ja {return "\(a)で一緒に\(b)"+(ask ? "やらない":"やろう")+end.replacingOccurrences(of:"?",with:"？").replacingOccurrences(of:"!",with:"！")}
        }
        return nil
    }
    static func line(_ value:String,source:Lang,target:Lang,style:Register)->String? {
        if let ready=exact(value,source:source,target:target,style:style) {return ready}
        guard value.count<=240 else{return nil}
        let parts=value.components(separatedBy:CharacterSet(charactersIn:",，、"))
        if parts.count>1 && parts.count<=4 {
            let hits=parts.compactMap{exact($0,source:source,target:target,style:style)}
            if hits.count==parts.count {return hits.joined(separator:target == .ja ? "、":", ")}
        }
        return nil
    }
    static func prepare(_ value:String,source:Lang,target:Lang,style:Register)->String {
        guard style != .polite,source == .en,target == .ko,value.count<=300,
              value.range(of:#"https?://|[@#:/]"#,options:.regularExpression)==nil else{return value}
        let expanded=["idk":"I don't know","wdym":"what do you mean","brb":"be right back","omw":"on my way","imo":"in my opinion","tbh":"to be honest","ngl":"not gonna lie","pls":"please","plz":"please","rn":"right now","btw":"by the way","nvm":"never mind","ikr":"I know, right","tysm":"thank you so much"]
        return value.components(separatedBy:" ").map{token in
            let (word,tail)=splitTone(token)
            guard let replacement=expanded[word.lowercased()] else{return token}
            return replacement+tail
        }.joined(separator:" ")
    }
}
