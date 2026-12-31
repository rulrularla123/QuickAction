import Foundation

// Integer nanodollars per token, standard short requests, December 2026.
// https://developers.openai.com/api/docs/pricing
// https://developers.openai.com/api/docs/models/gpt-5.4-mini
struct TokenPrice {
    let input, cached, output:Int
    init(_ engine:Engine) {
        switch engine {
        case .luna: (input,cached,output)=(100,10,500)
        case .mini: (input,cached,output)=(750,75,4500)
        case .terra:(input,cached,output)=(1000,50,5000)
        }
    }
    func estimate(_ usage:ChatResponse.Usage)->Int? {
        let total=usage.total_tokens
        guard (1...2_000_000).contains(total) else{return nil}
        guard let p=usage.prompt_tokens,let c=usage.completion_tokens,
              (0...total).contains(p),c==total-p else{return total*output}
        let hit=usage.prompt_tokens_details?.cached_tokens ?? 0
        let validHit=(0...p).contains(hit) ? hit:0
        return (p-validHit)*input + validHit*cached + c*output
    }
    func reserve(used:Int,inputBytes:Int,desired:Int)->(Int,Int)? {
        let prompt=(inputBytes+256)*input
        let available=MonthlyBudget.limit-used-prompt
        guard available>=160*output else{return nil}
        let cap=min(desired,available/output)
        return (cap,prompt+cap*output)
    }
}

// One shared budget per calendar month. A request retains its original month
// through cancellation and rollover. Unconfirmed charges retain the hold.
struct MonthlyBudget {
    static let limit=10_000_000_000
    let key:String
    let store:UserDefaults
    init(date:Date=Date(),store:UserDefaults = .standard) {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone = .current
        let c=calendar.dateComponents([.year,.month],from:date)
        key="qa.usage.\(c.year!).\(c.month!)"
        self.store=store
    }
    var tokens:Int {store.integer(forKey:key)}
    var costKey:String {key+".nanodollars"}
    var used:Int {
        if store.object(forKey:costKey) != nil {return store.integer(forKey:costKey)}
        // Legacy counters lack a model and input/output split. Avoid counting
        // automatic usage twice; apply the highest supported output rate.
        return max(tokens,store.integer(forKey:key+".auto"))*TokenPrice(.terra).output
    }
    func hold(_ value:Int)throws {
        guard value>0,used<=Self.limit-value else{throw ChatFailure("이번 달 번역 예산 부족")}
        store.set(used+value,forKey:costKey)
    }
    func settle(_ hold:Int,_ response:ChatResponse,model:Engine)->Int? {
        guard let usage=response.usage,let bill=TokenPrice(model).estimate(usage) else{return nil}
        store.set(max(0,used-hold)+bill,forKey:costKey)
        store.set(tokens+usage.total_tokens,forKey:key)
        return bill
    }
    static func usd(_ value:Int)->String {
        if value>0 && value<10_000 {return "<$0.00001"}
        return String(format:"$%.5f",locale:Locale(identifier:"en_US_POSIX"),Double(value)/1e9)
    }
}
