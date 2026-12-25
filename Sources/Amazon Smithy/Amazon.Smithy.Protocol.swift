extension Amazon.Smithy {

    public enum `Protocol`: String, Sendable, Hashable, CaseIterable {

        case restJSON = "aws.protocols#restJson1"

        case json10 = "aws.protocols#awsJson1_0"

        case json11 = "aws.protocols#awsJson1_1"

        case cbor = "smithy.protocols#rpcv2Cbor"

        case restXML = "aws.protocols#restXml"

        case query = "aws.protocols#awsQuery"

        case ec2 = "aws.protocols#ec2Query"
    }
}

extension Amazon.Smithy.`Protocol`: CustomStringConvertible {

    public var description: String { rawValue }
}
