import Foundation
import NaturalLanguage

enum Lang:String,CaseIterable,Identifiable {
    case ko,en,ja,zh="zh-Hans",es,fr,de
    var id:String {rawValue}
    var name:String {
        switch self {case .ko:return "한국어";case .en:return "영어";case .ja:return "일본어";case .zh:return "중국어(간체)";case .es:return "스페인어";case .fr:return "프랑스어";case .de:return "독일어"}
    }
    var voice:String {switch self{case .ko:return "ko-KR";case .en:return "en-US";case .ja:return "ja-JP";case .zh:return "zh-CN";case .es:return "es-ES";case .fr:return "fr-FR";case .de:return "de-DE"}}
    static func detect(_ text:String)->Lang{
        let s=String(text.prefix(1500))
        if s.range(of:"[가-힣]",options:.regularExpression) != nil{return .ko}
        if s.range(of:"[ぁ-ヿ]",options:.regularExpression) != nil{return .ja}
        if s.range(of:"[一-鿿]",options:.regularExpression) != nil{return .zh}
        if s.count<8 && s.allSatisfy({$0.isASCII}) {return .en}
        let lang=NLLanguageRecognizer.dominantLanguage(for:s)?.rawValue ?? "en"
        return Lang(rawValue:lang) ?? .en
    }
}
struct Reading {
    let sound:String, notation:String
    static func get(_ text:String,_ lang:Lang)->Reading? {
        let s=String(text.prefix(600))
        switch lang {case .en:return english(s);case .ja:return japanese(s);default:return nil}
    }
    static let dictionary:[String:String] = {
        guard let path=Bundle.main.url(forResource:"cmudict",withExtension:"dict"),let raw=try? String(contentsOf:path,encoding:.utf8) else{return [:]}
        var d=[String:String]()
        for line in raw.split(separator:"\n"){
            guard let i=line.firstIndex(of:" "),!line[..<i].contains("(") else{continue}
            d[String(line[..<i])]=String(line[line.index(after:i)...].prefix(while:{$0 != "#"}))
        }
        return d
    }()
    static let ipa=["AA":"ɑ","AE":"æ","AH":"ʌ","AO":"ɔ","AW":"aʊ","AY":"aɪ","EH":"ɛ","ER":"ɝ","EY":"eɪ","IH":"ɪ","IY":"i","OW":"oʊ","OY":"ɔɪ","UH":"ʊ","UW":"u","B":"b","CH":"tʃ","D":"d","DH":"ð","F":"f","G":"ɡ","HH":"h","JH":"dʒ","K":"k","L":"l","M":"m","N":"n","NG":"ŋ","P":"p","R":"ɹ","S":"s","SH":"ʃ","T":"t","TH":"θ","V":"v","W":"w","Y":"j","Z":"z","ZH":"ʒ"]
    static let onset=["B":7,"CH":14,"D":3,"DH":3,"F":17,"G":0,"HH":18,"JH":12,"K":15,"L":5,"M":6,"N":2,"P":17,"R":5,"S":9,"SH":9,"T":16,"TH":9,"V":7,"Z":12,"ZH":12,"":11]
    static let finals=["K":1,"L":8,"M":16,"N":4,"NG":21,"P":17,"T":19]
    static let vowels=["AA":0,"AE":1,"AH":4,"AO":8,"AW":0,"AY":0,"EH":5,"ER":4,"EY":5,"IH":20,"IY":20,"OW":8,"OY":8,"UH":13,"UW":13]
    static let extra=["AW":"우","AY":"이","EY":"이","OY":"이"]
    static func syll(_ c:Int,_ v:Int,_ t:Int=0)->String{String(UnicodeScalar(44032+(c*21+v)*28+t)!)}
    static func hangul(_ phones:[String])->String{
        var out="",i=0
        func at(_ k:Int)->String {k<phones.count ? phones[k]:"_"}
        while i<phones.count {
            var c="",glide=""
            if onset[at(i)] != nil {c=at(i);i+=1}
            if at(i)=="W" || at(i)=="Y" {glide=at(i);i+=1}
            if var v=vowels[at(i)] {
                let vowel=at(i);i+=1
                if glide=="W" {v=[0:9,1:10,4:14,5:15,20:16][v] ?? v}
                if glide=="Y" || c=="SH" {v=[0:2,1:3,4:6,5:7,8:12,13:17][v] ?? v}
                let tail=extra[vowel] ?? ""
                var t=0
                if let final=finals[at(i)],vowels[at(i+1)]==nil,
                   !(at(i)=="T" && at(i+1)=="_") {
                    t=final;i+=1
                }
                out+=syll(onset[c] ?? 11,v,tail.isEmpty ? t:0)
                if !tail.isEmpty {out+=t==0 ? tail:syll(11,tail=="이" ? 20:13,t)}
            }else if c != "" {out+=syll(onset[c] ?? 11,["JH","CH","SH"].contains(c) ? 20:18)}
            else if glide=="" {i+=1}
        }
        return out
    }
    static let common=["hello":"헬로","hi":"하이","how":"하우","are":"아","you":"유","your":"유어","i":"아이","the":"더","thank":"땡크","thanks":"땡크스","world":"월드","nice":"나이스","good":"굿","morning":"모닝","to":"투","meet":"미트","is":"이즈","where":"웨어","station":"스테이션","a":"어","it":"잇","today":"투데이","quick":"퀵","action":"액션","english":"잉글리시","please":"플리즈","can":"캔","this":"디스","what":"왓","for":"포","time":"타임","with":"위드","love":"러브","my":"마이","name":"네임","do":"두","like":"라이크","would":"우드"]
    static func english(_ text:String)->Reading{
        let s=text.replacingOccurrences(of:"’",with:"'")
        let regex=try! NSRegularExpression(pattern:"[A-Za-z]+(?:'[A-Za-z]+)*|[^A-Za-z]+")
        var ko="",ipaLine=""
        for m in regex.matches(in:s,range:NSRange(s.startIndex...,in:s)){
            let w=String(s[Range(m.range,in:s)!]),k=w.lowercased()
            guard let p=dictionary[k] else {ko+=w;ipaLine+=w;continue}
            let raw=p.split(separator:" ").map(String.init)
            let ph=raw.map{String($0.prefix(while:{!$0.isNumber}))}
            ko+=common[k] ?? hangul(ph)
            let multi=ph.filter{vowels[$0] != nil}.count>1
            for (j,a) in ph.enumerated(){
                if multi && raw[j].last=="1" {ipaLine+="ˈ"}
                ipaLine+=raw[j]=="AH0" ? "ə":raw[j]=="ER0" ? "ɚ":ipa[a] ?? a
            }
        }
        return Reading(sound:ko,notation:ipaLine)
    }
    static let mora:[String:String]={
        var result=[String:String]()
        for (key,row) in [("","아이우에오"),("k","카키쿠케코"),("g","가기구게고"),("s","사시스세소"),("z","자지즈제조"),("t","타치츠테토"),("d","다지즈데도"),("n","나니누네노"),("h","하히후헤호"),("b","바비부베보"),("p","파피푸페포"),("m","마미무메모"),("r","라리루레로"),("y","야이유예요"),("w","와위우웨오"),("f","파피후페포"),("j","자지주제조"),("sh","샤시슈셰쇼"),("ch","차치추체초"),("ts","차치츠체초"),("ky","캬키큐켸쿄"),("gy","갸기규계교"),("ny","냐니뉴녜뇨"),("hy","햐히휴혜효"),("ry","랴리류례료"),("by","뱌비뷰볘뵤"),("py","퍄피퓨폐표"),("my","먀미뮤몌묘")]{
            for (ch,k) in zip("aiueo",row){result[key+String(ch)]=String(k)}
        }
        result["gu"]="구";return result
    }()
    static func jpSound(_ raw:String)->String {
        var s=raw.lowercased()[...],out=""
        func close(_ final:Int){
            if let x=out.unicodeScalars.last?.value,x>=44032,x<=55203,(x-44032)%28==0 {out.removeLast();out+=String(UnicodeScalar(x+UInt32(final))!)}
            else if final==4{out+="응"}
        }
        while !s.isEmpty {
            if s.count>1 && s.first==s.dropFirst().first && "kstpch".contains(s.first!) {
                close(s.first=="k" ? 1:s.first=="p" ? 17:19);s.removeFirst();continue
            }
            if let k=(1...min(3,s.count)).reversed().first(where:{mora[String(s.prefix($0))] != nil}) {
                out+=mora[String(s.prefix(k))]!;s=s.dropFirst(k)
            }else if s.first=="n"{close(4);s.removeFirst();if s.first=="'"{s.removeFirst()}}
            else if s.first=="-" || s.first=="ー" {out+="ー";s.removeFirst()}
            else {out+=String(s.removeFirst())}
        }
        return out
    }
    static func japanese(_ text:String)->Reading{
        let s=text as CFString
        let tok=CFStringTokenizerCreate(nil,s,CFRange(location:0,length:CFStringGetLength(s)),kCFStringTokenizerUnitWordBoundary | kCFStringTokenizerAttributeLatinTranscription,Locale(identifier:"ja_JP") as CFLocale)!
        var jp=[String](),ko=[String]()
        let known=["は":"wa","へ":"e","を":"o","こんにちは":"konnichiwa","こんばんは":"konbanwa","日本":"nihon","日本語":"nihongo","明日":"ashita"]
        while !CFStringTokenizerAdvanceToNextToken(tok).isEmpty {
            let part=CFStringCreateWithSubstring(nil,s,CFStringTokenizerGetCurrentTokenRange(tok))! as String
            if part.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {continue}
            let raw=known[part] ?? (CFStringTokenizerCopyCurrentTokenAttribute(tok,kCFStringTokenizerAttributeLatinTranscription) as? String) ?? part
            let local=part.range(of:"[ぁ-ヿ一-鿿]",options:.regularExpression) != nil
            jp.append(local ? raw:part);ko.append(local ? jpSound(raw):part)
        }
        return Reading(sound:ko.joined(separator:" "),notation:jp.joined(separator:" "))
    }
}
