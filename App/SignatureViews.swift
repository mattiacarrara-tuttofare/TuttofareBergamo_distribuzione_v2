import SwiftUI
import TuttofareCore
import CoreGraphics
import CoreText
import QuickLook

struct ReportActions:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    let report:Report
    @State private var signing=false
    @State private var preview:URL?
    @State private var busy=false
    private var signature:Signature?{store.workspace.signatures.first{$0.report==report.id}}
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            if let signature {
                Label((signature.waiver ?? "").isEmpty ? "Firmato da "+signature.signer:"Firma non raccolta · motivo registrato",systemImage:(signature.waiver ?? "").isEmpty ? "signature":"doc.text").font(BrandFont.subheadline)
                Button(busy ? "Preparazione PDF…":"Apri rapporto PDF"){Task{busy=true;defer{busy=false};do{let copy=try await store.signatureCopy(signature.id);preview=try ReportPDF.make(copy)}catch{store.error=error.localizedDescription}}}.buttonStyle(SecondaryActionStyle()).disabled(busy)
            } else if !["closed","rejected"].contains(practice.status) && (store.person == .mattia || practice.assigned_to==store.person.rawValue) {
                Button{signing=true}label:{Label("Firma rapporto (facoltativa)",systemImage:"signature")}.buttonStyle(SecondaryActionStyle())
            }
        }.sheet(isPresented:$signing){ReportSignatureView(practice:practice,report:report)}.quickLookPreview($preview).onChange(of:preview){old,new in if new==nil,let old{try? FileManager.default.removeItem(at:old.deletingLastPathComponent())}}
    }
}
struct ReportSignatureView:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    let report:Report
    @State private var id=UUID().uuidString
    @State private var signer=""
    @State private var strokes:[[InkPoint]]=[]
    @State private var consent=false
    @State private var unavailable=false
    @State private var reason=""
    var body:some View {
        OperationForm(title:"Conferma rapporto",saveTitle:"Salva rapporto definitivo",valid:consent && (unavailable ? !reason.clean.isEmpty:!signer.clean.isEmpty && strokes.flatMap{$0}.count>=2),save:{await store.signReport(id:id,report:report.id,signer:unavailable ? "":signer,strokes:unavailable ? []:strokes,waiver:unavailable ? reason:"",consent:consent)}){
            Section("Rapporto da confermare"){Text(practice.client).font(BrandFont.headline);Text(practice.address);Text(report.notes);if !report.materials.isEmpty{Text("Materiali: "+report.materials)};Text(report.outcome=="completed" ? "Intervento concluso":report.outcome=="return_required" ? "Occorre tornare":"Intervento da proseguire").font(BrandFont.subheadline.weight(.semibold))}
            Section{Toggle("Non è possibile raccogliere la firma",isOn:$unavailable)}
            if unavailable {Section("Motivo obbligatorio"){TextField("Perché non è stata raccolta?",text:$reason,axis:.vertical).lineLimit(3...6)}}
            else {Section("Firma del cliente"){TextField("Nome e cognome del firmatario *",text:$signer);InkCanvas(strokes:$strokes).frame(height:180);Button("Cancella e ripeti firma"){strokes=[]}.font(BrandFont.caption)}}
            Section{Toggle(unavailable ? "Confermo il rapporto e il motivo indicato":"Il cliente ha letto il rapporto e conferma la firma",isOn:$consent);Text("Il rapporto confermato rimane nello storico e non può essere sovrascritto. La copia PDF contiene il riepilogo, la firma o il motivo della sua assenza, data e riferimento di verifica.").font(BrandFont.caption).foregroundStyle(.secondary)}
        }
    }
}
struct InkCanvas:View {
    @Binding var strokes:[[InkPoint]]
    @State private var current:[InkPoint]=[]
    var body:some View {
        GeometryReader{geometry in
            Canvas{context,size in
                for stroke in strokes+[current]{guard let first=stroke.first else{continue};var path=Path();path.move(to:CGPoint(x:first.x*size.width,y:first.y*size.height));for point in stroke.dropFirst(){path.addLine(to:CGPoint(x:point.x*size.width,y:point.y*size.height))};context.stroke(path,with:.color(.black),style:StrokeStyle(lineWidth:2.2,lineCap:.round,lineJoin:.round))}
            }.background(.white).overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Color.gray.opacity(0.4))).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged{value in guard strokes.count<128 && strokes.reduce(0,{$0+$1.count})+current.count<9999 else{return};current.append(InkPoint(x:min(1,max(0,value.location.x/max(1,geometry.size.width))),y:min(1,max(0,value.location.y/max(1,geometry.size.height)))))}.onEnded{_ in if current.count>=2{strokes.append(current)};current=[]})
                .accessibilityLabel("Spazio per la firma del cliente")
        }
    }
}
enum ReportPDF {
    static func make(_ copy:SignatureCopy)throws->URL {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("Tuttofare-rapporto-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let url=folder.appendingPathComponent("Rapporto-intervento.pdf")
        var page=CGRect(x:0,y:0,width:595,height:842)
        guard let context=CGContext(url as CFURL,mediaBox:&page,[kCGPDFContextTitle:"Rapporto di intervento — Tuttofare Bergamo",kCGPDFContextCreator:"Tuttofare Bergamo"] as CFDictionary)else{throw APIError.validation("Non è stato possibile preparare il PDF.")}
        let s=copy.snapshot
        let date=RomeDate.parse(s.signed_at)?.formatted(date:.abbreviated,time:.shortened) ?? s.signed_at
        let waiverText=s.waiver.isEmpty ? "":"\n\nFIRMA NON RACCOLTA\nMotivo registrato dall’operatore: \(s.waiver)"
        let text="\(s.client)\n\(s.address)\n\nLavoro: \(s.title)\n\nRAPPORTO DI INTERVENTO\n\(s.notes)\n\nMATERIALI\n\(s.materials.isEmpty ? "Nessun materiale indicato":s.materials)\n\nESITO\n\(s.outcome=="completed" ? "Intervento concluso":s.outcome=="return_required" ? "Occorre tornare":"Da proseguire")\(waiverText)\n\nOperatore: \(s.author)\nConfermato il: \(date)\nRiferimento rapporto: \(s.report)"
        let attrs:[NSAttributedString.Key:Any]=[kCTFontAttributeName as NSAttributedString.Key:CTFontCreateWithName("Helvetica" as CFString,11,nil),kCTForegroundColorAttributeName as NSAttributedString.Key:CGColor(gray:0.1,alpha:1)]
        let attributed=NSAttributedString(string:text,attributes:attrs)
        let framesetter=CTFramesetterCreateWithAttributedString(attributed)
        var location=0,pageNumber=1
        repeat {
            context.beginPDFPage(nil);header(context,page:pageNumber)
            let path=CGPath(rect:CGRect(x:42,y:65,width:511,height:690),transform:nil)
            let frame=CTFramesetterCreateFrame(framesetter,CFRange(location:location,length:0),path,nil);CTFrameDraw(frame,context)
            let range=CTFrameGetVisibleStringRange(frame);guard range.length>0 else{context.endPDFPage();context.closePDF();throw APIError.validation("Il rapporto è troppo lungo per la copia PDF.")};location+=range.length
            context.endPDFPage();pageNumber+=1
        }while location<attributed.length
        context.beginPDFPage(nil);header(context,page:pageNumber)
        draw(s.waiver.isEmpty ? "Firma di \(s.signer)":"Firma non raccolta",at:CGPoint(x:42,y:735),context:context,size:16)
        let confirmation=s.waiver.isEmpty ? "Il cliente ha confermato il rapporto sopra riportato.":"Il motivo completo è riportato nelle pagine del rapporto."
        let note=NSAttributedString(string:confirmation,attributes:attrs)
        CTFrameDraw(CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(note),CFRange(location:0,length:0),CGPath(rect:CGRect(x:42,y:450,width:511,height:260),transform:nil),nil),context)
        if s.waiver.isEmpty {
            let box=CGRect(x:42,y:240,width:511,height:180)
            context.setStrokeColor(CGColor(gray:0.75,alpha:1));context.stroke(box)
            context.setStrokeColor(CGColor(gray:0.05,alpha:1));context.setLineWidth(2);context.setLineCap(.round)
            for stroke in s.strokes{guard let first=stroke.first else{continue};context.beginPath();context.move(to:CGPoint(x:box.minX+first.x*box.width,y:box.maxY-first.y*box.height));for p in stroke.dropFirst(){context.addLine(to:CGPoint(x:box.minX+p.x*box.width,y:box.maxY-p.y*box.height))};context.strokePath()}
        }
        draw("Registrato da \(s.author) · \(date)",at:CGPoint(x:42,y:205),context:context,size:10)
        draw("Riferimento di verifica SHA-256",at:CGPoint(x:42,y:160),context:context,size:10)
        draw(copy.digest,at:CGPoint(x:42,y:140),context:context,size:8)
        draw("Pratica \(s.practice)",at:CGPoint(x:42,y:115),context:context,size:9)
        context.endPDFPage();context.closePDF()
        try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:url.path)
        #endif
        return url
    }
    private static func header(_ context:CGContext,page:Int){context.setFillColor(CGColor(red:0.86,green:0.06,blue:0.15,alpha:1));context.fill(CGRect(x:42,y:785,width:511,height:3));draw("TUTTOFARE BERGAMO",at:CGPoint(x:42,y:802),context:context,size:16);draw("Rapporto di intervento · \(page)",at:CGPoint(x:42,y:35),context:context,size:9)}
    private static func draw(_ text:String,at point:CGPoint,context:CGContext,size:CGFloat){let a=NSAttributedString(string:text,attributes:[kCTFontAttributeName as NSAttributedString.Key:CTFontCreateWithName("Helvetica" as CFString,size,nil),kCTForegroundColorAttributeName as NSAttributedString.Key:CGColor(gray:0.1,alpha:1)]);context.textPosition=point;CTLineDraw(CTLineCreateWithAttributedString(a),context)}
}
