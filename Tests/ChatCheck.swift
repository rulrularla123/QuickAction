import AppKit
@main struct ChatCheck {
    @MainActor static func main() async throws {
        let sample="""
        민지  오늘 오후 9:41
        trust me i never miss
        Bean — Today at 9:42 PM
        bro you just missed every shot (edited)
        민지  오늘 오후 9:43
        warning shots 💀 (수정됨)
        """
        let d=Dialogue.parse(sample)!
        precondition(d.ids == [1,2,1] && d.shouldUseAI)
        precondition(d.names == ["민지","Bean","민지"] && !d.text.contains("수정") && !d.text.contains("9:41"))
        precondition(ChatPlan.direction(d.text,preferred:.en)==(.en,.ko))
        let plan=ChatPlan(source:.en,target:.ko,style:.game,model:.luna,focus:d.text,background:"",turns:[],speakerIDs:d.ids)
        let json=try plan.request("dummy").httpBody!
        let request=String(decoding:json,as:UTF8.self)
        precondition(!request.contains("민지") && !request.contains("Bean") && !request.contains("9:41"))
        let (cap,reservation)=try plan.budgeted(used:0)
        precondition((try? plan.budgeted(used:MonthlyBudget.limit-1))==nil)
        print("Prompt bytes",json.count,"reservation",reservation)
        precondition(ChatPlan.direction("baron ㄱㄱ",preferred:.ja)==(.ko,.ja))
        precondition(ChatPlan.direction("no way ㅋㅋ",preferred:.ja)==(.en,.ko))
        let reply="아니 ㅋㅋ 다 빗맞힌 게 아니라 경고 사격이었다고"
        let outgoing=ChatPlan(source:.ko,target:.en,style:.game,model:.luna,focus:reply,background:"",turns:[Turn(original:"bro you missed every shot",translation:"야 너 한 발도 못 맞혔잖아")])
        let outboundRequest=try outgoing.request("dummy")
        precondition(String(decoding:outboundRequest.httpBody!,as:UTF8.self).contains("내가 보낼 답장"))
        if CommandLine.arguments.contains("--live-reply") {
            for lang in [Lang.en,.ja] {
                var o=outgoing;o.target=lang
                do{
                    let r=try await o.submit()
                    print(lang.rawValue,r.usage?.total_tokens ?? 0,try r.answer().translation)
                }catch{print(error.localizedDescription);exit(2)}
            }
            return
        }
        if CommandLine.arguments.contains("--live-example") {
            do{
                let r=try await plan.submit(cap:cap)
                print("example tokens",r.usage?.total_tokens ?? 0)
                let a=try r.answer(rows:plan.chatRows)
                print(d.display(a.translation),a.note)
            }catch{print("Live test:",error.localizedDescription);exit(2)}
            return
        }
        let negative=["meet at 10:30","Meet me at 8:30 PM","Lunch at 12:00 PM\nBring your laptop","Time: 12:00\nName: Bob","I edited this","We play tomorrow at 9:30 PM","12:30","We meet at 7:15 (not 7:30)"]
        for value in negative {precondition(Dialogue.parse(value)==nil,value)}
        let mixed=Dialogue.parse("Nova\nToday at 9:41 PM\nlets go\n하늘 오후 9:42\n오키 지금 바로 갈게")!
        precondition(mixed.names==["Nova","하늘"] && mixed.direction(preferred:.ja)==(.en,.ko))
        precondition(ChatPlan.direction("どういうことㅋㅋ",preferred:.en)==(.ja,.ko))
        precondition(ShortReply.match("ㄲㅂ",source:.ko,target:.ja,style:.game)=="惜しい")
        precondition(ShortReply.match("ㄲㅂ",source:.ko,target:.en,style:.polite)==nil)
        let basic=Dialogue.parse("Umi 어제 오전 10:34\nGood morning (수정됨)")!
        precondition(!basic.shouldUseAI && basic.text=="Good morning")
        precondition(Dialogue.parse("GG — Today at 11:00 AM\nnt lol")!.shouldUseAI)
        precondition(Dialogue.parse("yeah right",discord:true)!.shouldUseAI)
        precondition(Dialogue.parse("Hello",discord:true)!.shouldUseAI==false)
        precondition(Dialogue.parse("민수 오후 2:10\nmeet at 8:30\nok (수정됨)")!.text=="meet at 8:30\nok")
        precondition(Dialogue.parse("Rin 今日 12:33\n草 (編集済み)")!.text=="草")
        precondition(Dialogue.parse("Kai: go ahead\nLee: okay",discord:true)!.shouldUseAI)
        precondition(Dialogue.parse("A: password is 123456\nB: lol",discord:true)!.shouldUseAI==false)
        let incomplete=ChatResponse(choices:[.init(message:.init(content:#"{"lines":["only one"],"note":""}"#),finish_reason:"stop")],usage:nil)
        precondition((try? incomplete.answer(rows:3))==nil)
        print("PASS dialogue cleanup, routing, safety and monthly reservations")
        let image=NSImage(size:NSSize(width:580,height:172))
        image.lockFocus()
        NSColor(white:0.17,alpha:1).setFill()
        NSRect(x:0,y:0,width:580,height:172).fill()
        func put(_ s:String,_ x:Int,_ y:Int,_ size:CGFloat,_ light:CGFloat){
            (s as NSString).draw(at:NSPoint(x:x,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:size),.foregroundColor:NSColor(white:light,alpha:1)])
        }
        put("Nova",14,132,22,1);put("Today at 8:45 PM",95,134,15,0.7)
        put("trust me I never miss",14,97,23,0.94)
        put("Max",14,56,22,1);put("Today at 8:46 PM",95,58,15,0.7)
        put("that aged well",14,22,23,0.94);put("(edited)",200,24,15,0.68)
        image.unlockFocus()
        let ocr=try Utility.recognize(image.tiffRepresentation!)
        print("fixture",ocr)
        guard let parsed=Dialogue.parse(ocr,discord:true),parsed.multiple,parsed.shouldUseAI,!parsed.text.contains("Today"),!parsed.text.contains("edited") else{print("fixture failed");exit(3)}
        print("PASS dark chat OCR and speaker labels",parsed.display(parsed.text))
    }
}
