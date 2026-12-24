"
I keep the elements that go through me, as bytes in the memory of the worker. A partition counts as kept when all of it has passed. The next steps get the elements after they were written: a block that changes one does not change what is kept.

In a run that stops at the first elements I keep nothing.
"
Class {
	#name : 'DsKeepStep',
	#superclass : 'DsStep',
	#instVars : [
		'id',
		'offset',
		'goesToDisk'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeepStep class >> id: anInteger offset: anotherInteger goesToDisk: aBoolean [

	^ self new
		  setId: anInteger offset: anotherInteger goesToDisk: aBoolean;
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
	"To write a chunk I collect elements before they go on. A run that stops at the first ones must not compute more, and would keep nothing: they go straight on."

	| writer |
	aRun needsAll ifFalse: [ ^ aBlock ].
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

{ #category : 'initialization' }
DsKeepStep >> setId: anInteger offset: anotherInteger goesToDisk: aBoolean [

	id := anInteger.
	offset := anotherInteger.
	goesToDisk := aBoolean
]
