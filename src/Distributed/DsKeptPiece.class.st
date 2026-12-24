"
I am a kept partition as a task reads it. My part says where the chunks are, in memory or in a file.
"
Class {
	#name : 'DsKeptPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'part'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeptPiece class >> part: aPart [

	^ self new
		  setPart: aPart;
		  yourself
]

{ #category : 'reading' }
DsKeptPiece >> do: aBlock in: aRun [

	aRun chunksOf: { part } do: [ :records | records do: aBlock ]
]

{ #category : 'testing' }
DsKeptPiece >> isKept [

	^ true
]

{ #category : 'accessing' }
DsKeptPiece >> label [

	^ 'kept, ' , part rows printString , ' records'
]

{ #category : 'accessing' }
DsKeptPiece >> part [
	"The DsMemoryPart or the DsPart that has it."

	^ part
]

{ #category : 'reading' }
DsKeptPiece >> readBy: aReader in: aRun into: aBlock [
	"The chunks tell all: the reader was for what I was made from."

	self do: aBlock in: aRun
]

{ #category : 'initialization' }
DsKeptPiece >> setPart: aPart [

	part := aPart
]
