"
I am a collection whose partitions are all in files of the pool, on its machine. A lost worker takes nothing of me with it, so nobody needs to know how my elements were made: that is what cuts a long history.

	sums := (pool partition: (1 to: 1000)) saved.
	sums kept report

New code does not change me: my elements are those that were computed when I was saved, and they stay in the same partitions. I remember which code that was: with other code, a key may belong in another partition (see DsNode>>#hasCurrentCut).
"
Class {
	#name : 'DsSaved',
	#superclass : 'DsKept',
	#instVars : [
		'failures',
		'codeNumber'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsSaved class >> pool: aPool label: aString [

	^ self pool: aPool label: aString goesToDisk: true
]

{ #category : 'saving' }
DsSaved >> add: aStored at: index [
	"The file of a partition is mine from now on."

	lock critical: [
			| part |
			part := (aStored partsAt: 1)
				        ifEmpty: [ DsPart storage: aStored storage path: nil extents: #(  ) ]
				        ifNotEmpty: [ :parts | parts first ].
			records at: index put: ((DsKeptRecord index: index)
					 part: part;
					 yourself) ]
]

{ #category : 'accessing' }
DsSaved >> directory [

	^ pool directory / (DsKeptStore directoryNameOf: id)
]

{ #category : 'saving' }
DsSaved >> fileFor: index [
	"Where the partition will be."

	^ self directory ensureCreateDirectory / index printString
]

{ #category : 'changing' }
DsSaved >> forgetStorage: aStorage path: aPathOrNil [
	"My files are on the machine of the pool, where no worker can lose them. Who cannot read them tries again, on another worker perhaps. When that does not help, I say so."

	(self isIn: aStorage path: aPathOrNil) ifFalse: [ ^ self ].
	failures := failures + 1.
	(failures > (self uses // 2 max: 20) or: [ aPathOrNil isNotNil and: [ aPathOrNil asFileReference exists not ] ]) ifTrue: [
		super forgetStorage: aStorage path: nil ]
]

{ #category : 'saving' }
DsSaved >> has: index [

	^ (self recordAt: index) isNotNil
]

{ #category : 'initialization' }
DsSaved >> initialize [

	super initialize.
	failures := 0
]

{ #category : 'testing' }
DsSaved >> isOfCurrentCode [
	"Whether no code has changed since the job that wrote my files began."

	^ codeNumber = pool codeNumber
]

{ #category : 'planning' }
DsSaved >> partitionCount: anInteger [

	self expect: (1 to: anInteger)
]

{ #category : 'initialization' }
DsSaved >> setPool: aPool label: aString goesToDisk: aBoolean [

	super setPool: aPool label: aString goesToDisk: aBoolean.
	codeNumber := aPool codeNumber
]

{ #category : 'errors' }
DsSaved >> signalGone [

	DsError signal: (isDropped
			 ifTrue: [ 'The files of this saved collection were dropped: ' ]
			 ifFalse: [ 'The files of this saved collection are gone, or the workers cannot read them: ' ]) , label
]

{ #category : 'printing' }
DsSaved >> title [

	^ 'Saved: ' , label
]
