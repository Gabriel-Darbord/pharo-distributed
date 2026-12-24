"
I am one message of a DsConnection: a kind, a number that says which task it is about, and bytes.
"
Class {
	#name : 'DsFrame',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'id',
		'bytes'
	],
	#category : 'Distributed-Network',
	#package : 'Distributed',
	#tag : 'Network'
}

{ #category : 'converting' }
DsFrame class >> byteOf: aKind [

	^ self kinds indexOf: aKind ifAbsent: [ self error: aKind printString , ' is no kind of frame' ]
]

{ #category : 'instance creation' }
DsFrame class >> kind: aSymbol id: anInteger bytes: aByteArray [

	^ self new
		  setKind: aSymbol id: anInteger bytes: aByteArray;
		  yourself
]

{ #category : 'converting' }
DsFrame class >> kindOf: aByte [
	"Answer nil when no kind has this number: the other side is not one of ours."

	^ self kinds at: aByte ifAbsent: [ nil ]
]

{ #category : 'accessing' }
DsFrame class >> kinds [
	"The kinds of frames. The place of a kind is its number on the network.
	Both sides at first: challenge, answer, proof. To a worker: program, forget, task, cancel, places, clean, quit, drop, discard, limit. From a worker: ready, beat, result, failure, cancelled, kept. Between a DsDataFetcher and a DsDataServer: fetch, data, missing."

	^ #( challenge answer proof program forget task cancel places clean quit ready beat result failure cancelled fetch data missing
	     kept drop discard limit )
]

{ #category : 'accessing' }
DsFrame >> bytes [

	^ bytes
]

{ #category : 'accessing' }
DsFrame >> id [

	^ id
]

{ #category : 'accessing' }
DsFrame >> kind [

	^ kind
]

{ #category : 'accessing' }
DsFrame >> object [
	"Answer the object that the bytes hold. Only for a frame of someone who has proved to know the secret."

	^ DsSerializer objectFrom: bytes
]

{ #category : 'printing' }
DsFrame >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: kind;
		space;
		print: id;
		nextPutAll: ', ';
		print: bytes size;
		nextPutAll: ' bytes)'
]

{ #category : 'initialization' }
DsFrame >> setKind: aSymbol id: anInteger bytes: aByteArray [

	kind := aSymbol.
	id := anInteger.
	bytes := aByteArray
]
