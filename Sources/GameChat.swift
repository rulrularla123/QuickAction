import Foundation

struct GameCall:Identifiable,Equatable {
    let id:Int
    let group,english,korean,note:String
    let forms:[String]
    var hint:String {
        "[\(group)] \(english) ≈ \(korean)" + (note.isEmpty ? "":" (\(note))")
    }
}
enum GameChat {
    static func words(_ text:String)->[String]{
        text.lowercased().replacingOccurrences(of:"’",with:"").replacingOccurrences(of:"'",with:"")
            .split(whereSeparator:{!$0.isLetter && !$0.isNumber}).map(String.init)
    }
    static let all:[GameCall]={
        guard let url=Bundle.main.url(forResource:"GameChat",withExtension:"txt"),
              let raw=try? String(contentsOf:url,encoding:.utf8) else{return []}
        var rows=[GameCall](),group=""
        for row in raw.split(separator:"\n"){
            if row.hasPrefix("# "){group=String(row.dropFirst(2));continue}
            let c=row.split(separator:"|",omittingEmptySubsequences:false).map(String.init)
            guard c.count>=2 else{continue}
            let aliases=c.count>2 ? c[2].split(separator:",").map(String.init):[]
            let forms=([c[0],c[1]]+aliases).map{words($0).joined(separator:" ")}
            rows.append(GameCall(id:rows.count,group:group,english:c[0],korean:c[1],note:c.count>3 ? c[3]:"",forms:forms))
        }
        return rows
    }()
    static let index:[String:[GameCall]]={
        var dict=[String:[GameCall]]()
        for row in all {
            for key in Set(row.forms) where !key.isEmpty{dict[key,default:[]].append(row)}
        }
        return dict
    }()
    static func search(_ input:String,group:String)->[GameCall]{
        let term=words(input).joined(separator:" ")
        let found=all.filter{(group=="전체" || $0.group==group) && (term.isEmpty || $0.forms.contains(where:{$0.contains(term)}))}
        if term.isEmpty{return found}
        return found.filter{$0.forms.contains(term)} + found.filter{!$0.forms.contains(term)}
    }
    static func matches(_ input:String,limit:Int=5)->[GameCall]{
        let tokens=words(String(input.prefix(2400)))
        var cursor=0,out=[GameCall](),seen=Set<Int>()
        while cursor<tokens.count && out.count<limit {
            var offset=1
            for n in stride(from:min(10,tokens.count-cursor),through:1,by:-1){
                let key=tokens[cursor..<(cursor+n)].joined(separator:" ")
                if let hits=index[key]{
                    for hit in hits where seen.insert(hit.id).inserted {out.append(hit)}
                    offset=n
                    break
                }
            }
            cursor+=offset
        }
        return Array(out.prefix(limit))
    }
    static func knownEnglish(_ value:String)->Bool {
        guard value.count<=128,value.allSatisfy({$0.isASCII}) else{return false}
        return index[words(value).joined(separator:" ")] != nil
    }
    static func guide(_ input:String)->String {
        let hits=matches(input)
        guard !hits.isEmpty else{return ""}
        return "게임 표현 후보 (상황과 어울릴 때만 참고하고, 문맥이 다르면 무시한다). 한국어에서 영어로는 실제 채팅처럼 줄여도 좋다.\n"+hits.map(\.hint).joined(separator:"\n")
    }
}
