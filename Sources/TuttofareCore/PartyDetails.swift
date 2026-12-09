import Foundation

public struct PartyDetails:Codable,Sendable,Equatable {
    public var kind="private"
    public var first_name=""
    public var last_name=""
    public var company_name=""
    public var tax_code=""
    public var vat_number=""
    public var address=""
    public var postal_code=""
    public var city=""
    public var province=""
    public var sdi=""
    public var pec=""
    public var notes=""
    public init() {}
    public var fullName:String {kind == "company" ? company_name : [first_name,last_name].filter{!$0.isEmpty}.joined(separator:" ")}
    public var complete:Bool { !address.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && (kind == "company" ? !company_name.isEmpty && (!tax_code.isEmpty || !vat_number.isEmpty) : !first_name.isEmpty && !last_name.isEmpty && !tax_code.isEmpty) }
    public var displayAddress:String {[address,[postal_code,city,province].filter{!$0.isEmpty}.joined(separator:" ")].filter{!$0.isEmpty}.joined(separator:", ")}
    enum CodingKeys:String,CodingKey {case kind,first_name,last_name,company_name,tax_code,vat_number,address,postal_code,city,province,sdi,pec,notes}
    public init(from decoder:Decoder)throws {let c=try decoder.container(keyedBy:CodingKeys.self)
        kind=try c.decodeIfPresent(String.self,forKey:.kind) ?? "private"
        first_name=try c.decodeIfPresent(String.self,forKey:.first_name) ?? ""
        last_name=try c.decodeIfPresent(String.self,forKey:.last_name) ?? ""
        company_name=try c.decodeIfPresent(String.self,forKey:.company_name) ?? ""
        tax_code=try c.decodeIfPresent(String.self,forKey:.tax_code) ?? ""
        vat_number=try c.decodeIfPresent(String.self,forKey:.vat_number) ?? ""
        address=try c.decodeIfPresent(String.self,forKey:.address) ?? ""
        postal_code=try c.decodeIfPresent(String.self,forKey:.postal_code) ?? ""
        city=try c.decodeIfPresent(String.self,forKey:.city) ?? ""
        province=try c.decodeIfPresent(String.self,forKey:.province) ?? ""
        sdi=try c.decodeIfPresent(String.self,forKey:.sdi) ?? ""
        pec=try c.decodeIfPresent(String.self,forKey:.pec) ?? ""
        notes=try c.decodeIfPresent(String.self,forKey:.notes) ?? ""
    }
}
