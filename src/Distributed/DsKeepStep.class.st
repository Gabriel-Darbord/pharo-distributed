"
I keep the elements that go through me, as bytes in the memory of the worker. A partition counts as kept when all of it has passed. The next steps get the elements after they were written: a block that changes one does not change what is kept.
"
Class {
	#name : 'DsKeepStep',
	#superclass : 'DsStep',
	#instVars : [
		'id',
		'offset',
		'goesToDisk',
		'limit'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeepStep class >> id: anInteger offset: anotherInteger goesToDisk: aBoolean limit: bytesOrNil [

	^ self new
		  setId: anInteger
		  offset: anotherInteger
		  goesToDisk: aBoolean
		  limit: bytesOrNil;
		  yourself
]

{ #category : 'accessing' }
DsKeepStep >> goesToDisk [

	^ goesToDisk
]

{ #category : 'accessing' }
DsKeepStep >> id [

	^ id
]

{ #category : 'accessing' }
DsKeepStep >> indexIn: aRun [

	^ offset + aRun position
]

{ #category : 'operations' }
DsKeepStep >> into: aBlock in: aRun [

	| writer |
	writer := DsKeptWriter
		          step: self
		          index: (self indexIn: aRun)
		          next: aBlock
		          in: aRun.
	aRun closeAtEnd: writer.
	aRun atEnd: [ writer finish ].
	^ [ :each | writer add: each ]
]

{ #category : 'testing' }
DsKeepStep >> keepsKeys [

	^ true
]

{ #category : 'testing' }
DsKeepStep >> keepsPlaces [

	^ true
]

{ #category : 'keeping' }
DsKeepStep >> keptPieceIn: aRun [

	^ aRun keptStore pieceOf: id index: (self indexIn: aRun)
]

{ #category : 'accessing' }
DsKeepStep >> label [

	^ goesToDisk
		  ifTrue: [ 'keep' ]
		  ifFalse: [ 'keep in memory' ]
]

{ #category : 'accessing' }
DsKeepStep >> limit [
	"How many bytes a worker may keep, of all collections, or nil for what the worker finds right."

	^ limit
]

{ #category : 'initialization' }
DsKeepStep >> setId: anInteger offset: anotherInteger goesToDisk: aBoolean limit: bytesOrNil [

	id := anInteger.
	offset := anotherInteger.
	goesToDisk := aBoolean.
	limit := bytesOrNil
]
