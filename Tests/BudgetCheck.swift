import Foundation
@main struct Checks {
    static func main() throws {
        let price=TokenPrice(.luna)
        let fixture=Data(#"{"choices":[],"usage":{"prompt_tokens":200,"prompt_tokens_details":{"cached_tokens":50},"completion_tokens":80,"total_tokens":280}}"#.utf8)
        let response=try JSONDecoder().decode(ChatResponse.self,from:fixture)
        let usage=response.usage!
        precondition(price.estimate(usage)==55_500)
        precondition(TokenPrice(.mini).estimate(usage)==476_250)
        precondition(TokenPrice(.terra).estimate(usage)==552_500)
        let limit=MonthlyBudget.limit
        precondition(limit==10_000_000_000)
        precondition(price.reserve(used:limit,inputBytes:10,desired:200)==nil)
        let amount=price.reserve(used:limit-180_000,inputBytes:544,desired:800)!
        precondition(amount.0==200 && amount.1==180_000)
        let suite="test.quickaction."+UUID().uuidString
        let store=UserDefaults(suiteName:suite)!
        defer {store.removePersistentDomain(forName:suite)}
        var c=Calendar(identifier:.gregorian);c.timeZone = .current
        let date=c.date(from:DateComponents(year:2026,month:12,day:31,hour:23,minute:59))!
        let month=MonthlyBudget(date:date,store:store)
        let next=MonthlyBudget(date:date.addingTimeInterval(90),store:store)
        store.set(974,forKey:month.key)
        store.set(200,forKey:month.key+".auto")
        precondition(month.used==4_870_000)
        try month.hold(100_000)
        try month.hold(200_000)
        precondition(month.used==5_170_000 && next.used==0)
        precondition(month.settle(100_000,response,model:.luna)==55_500)
        precondition(month.used==5_125_500 && month.tokens==1254)
        precondition(month.settle(200_000,ChatResponse(choices:[],usage:nil),model:.luna)==nil)
        precondition(month.used==5_125_500)
        try month.hold(limit-month.used)
        do {try month.hold(1);fatalError("overspend")}catch is ChatFailure {}
        precondition(MonthlyBudget(date:date,store:store).used==limit && next.used==0)
        print("PASS USD rates, cache, legacy migration, missing usage, shared cap and month change")
        let cases:[(Lang,Lang,String,String)]=[
          (.en,.ko,"brb","잠깐 갔다 올게"),(.en,.ko,"jg no f, peel for adc pls","정글 노플, 원딜 좀 지켜줘"),
          (.en,.ko,"my bad lol","내 실수야ㅋㅋ"),(.ja,.ko,"それなｗｗ","내 말이ㅋㅋ"),
          (.ja,.ko,"了解","알겠어"),(.ko,.ja,"아깝다ㅋㅋ","惜しいｗ"),(.ko,.en,"바론 ㄱㄱ","baron now"),
          (.ko,.ja,"원딜 봐줘","ADC守って"),(.ko,.en,"나도 몰라","idk either")]
        for (src,dst,s,out) in cases {
            let hit=LocalChat.line(s,source:src,target:dst,style:.game)
            guard out==hit else{print("Mismatch",s,hit ?? "none",out);exit(1)}
        }
        precondition(LocalChat.line("A clean room",source:.en,target:.ko,style:.game)==nil)
        precondition(LocalChat.line("last one",source:.en,target:.ko,style:.game)==nil)
        precondition(LocalChat.line("my bad",source:.en,target:.ko,style:.polite)==nil)
        precondition(ChatPlan.direction("了解",preferred:.en)==(.ja,.ko))
        precondition(LocalChat.prepare("idk where u are rn",source:.en,target:.ko,style:.game)=="I don't know where u are right now")
        let start=Date()
        for _ in 0..<100 {
            for (src,dst,s,_) in cases {_=LocalChat.line(s,source:src,target:dst,style:.game)}
        }
        print("PASS",cases.count,"EN/JA/KO checks. Mean lookup ms:",Date().timeIntervalSince(start)*10/Double(cases.count))
    }
}
