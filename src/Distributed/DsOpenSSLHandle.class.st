"
I hold the address of something that OpenSSL allocated for an object, and free it once: when I am asked to, or when that object is garbage collected.

	handle := DsOpenSSLHandle on: anAddress library: DsLibSSL uniqueInstance selector: #freeContext: owner: anObject.
	handle isFree. ""false""
	handle free

The address means nothing in an image that was saved and started again, such as the copy that a worker starts from. There I count as free.
"
Class {
	#name : 'DsOpenSSLHandle',
	#superclass : 'Object',
	#instVars : [
		'address',
		'library',
		'selector',
		'session'
	],
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'instance creation' }
DsOpenSSLHandle class >> on: anExternalAddress library: aLibrary selector: aSelector owner: anObject [
	"I do not know the owner: it would never be collected."

	| handle |
	handle := self new
		          setAddress: anExternalAddress library: aLibrary selector: aSelector;
		          yourself.
	anObject finalizationRegistry add: anObject finalizer: handle.
	^ handle
]

{ #category : 'accessing' }
DsOpenSSLHandle >> address [

	^ address
]

{ #category : 'finalization' }
DsOpenSSLHandle >> finalize [

	self free
]

{ #category : 'operations' }
DsOpenSSLHandle >> free [

	DsOpenSSL critical: [
			self isFree ifFalse: [
					library perform: selector with: address.
					address := nil ] ]
]

{ #category : 'testing' }
DsOpenSSLHandle >> isFree [

	^ address isNil or: [ session ~~ Smalltalk session ]
]

{ #category : 'initialization' }
DsOpenSSLHandle >> setAddress: anExternalAddress library: aLibrary selector: aSelector [

	address := anExternalAddress.
	library := aLibrary.
	selector := aSelector.
	session := Smalltalk session
]
