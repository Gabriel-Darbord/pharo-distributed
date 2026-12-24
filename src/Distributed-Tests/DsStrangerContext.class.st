"
I am TLS as a stranger uses it: I accept every certificate, and can show none, or speak an old version only.

	DsStrangerContext withoutCertificate.
	DsStrangerContext secret: 'a long shared secret' asByteArray upTo: 16r0303 ""TLS 1.2""
"
Class {
	#name : 'DsStrangerContext',
	#superclass : 'DsTlsContext',
	#instVars : [
		'protocol',
		'showsCertificate'
	],
	#category : 'Distributed-Tests-Network',
	#package : 'Distributed-Tests',
	#tag : 'Network'
}

{ #category : 'instance creation' }
DsStrangerContext class >> secret: aByteArray upTo: aProtocolNumber [

	^ self new
		  protocol: aProtocolNumber;
		  setSecret: aByteArray;
		  yourself
]

{ #category : 'instance creation' }
DsStrangerContext class >> withoutCertificate [

	^ self new
		  showsCertificate: false;
		  setSecret: 'whatever' asByteArray;
		  yourself
]

{ #category : 'private' }
DsStrangerContext >> demandCertificate [
	"Of nobody."

	
]

{ #category : 'private' }
DsStrangerContext >> identifyWith: seed [

	^ showsCertificate not or: [ super identifyWith: seed ]
]

{ #category : 'initialization' }
DsStrangerContext >> initialize [

	super initialize.
	showsCertificate := true
]

{ #category : 'accessing' }
DsStrangerContext >> lowestProtocol [

	^ protocol ifNil: [ super lowestProtocol ]
]

{ #category : 'accessing' }
DsStrangerContext >> protocol: aNumber [

	protocol := aNumber
]

{ #category : 'private' }
DsStrangerContext >> restrict [

	| setHighestProtocol |
	setHighestProtocol := 124.
	^ super restrict and: [
		  protocol isNil or: [ (self ssl controlContext: self address command: setHighestProtocol number: protocol) = 1 ] ]
]

{ #category : 'accessing' }
DsStrangerContext >> showsCertificate: aBoolean [

	showsCertificate := aBoolean
]
