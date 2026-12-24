"
I read the source of a block and refuse it, with a DsNotSendable, when it would not do in another image what it does here.

	(DsBlockCheck on: [ :each | each * 2 ]) checked

I refuse a block that
- uses self, super, thisContext or an instance variable: the object it belongs to stays here;
- returns from its method with ^: the method is not running there;
- assigns a variable defined outside of it: only the copy of the worker would change.

A block may read the variables defined outside of it. I answer a copy of the block, made by a DsBlockSnapshot, that has their values of now. What the method assigns later does not change it. So a collection takes the values when it is made, and a task when it is sent.

The copy has nothing that ties it to its method.

"
Class {
	#name : 'DsBlockCheck',
	#superclass : 'Object',
	#instVars : [
		'block',
		'declared'
	],
	#classVars : [
		'Lock'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'private' }
DsBlockCheck class >> forgetSession [
	"A process of the image that was saved or copied may have held the lock."

	Lock := Mutex new
]

{ #category : 'class initialization' }
DsBlockCheck class >> initialize [

	SessionManager default registerUserClassNamed: self name.
	self forgetSession
]

{ #category : 'instance creation' }
DsBlockCheck class >> on: aBlock [

	^ self new
		  setBlock: aBlock;
		  yourself
]

{ #category : 'accessing' }
DsBlockCheck class >> sourceNodeOf: aBlock [
	"One process at a time. The blocks of a method share its syntax tree, which finds its blocks with the help of a compiled form. The compiler makes that form at the first question, and fails when a second process asks meanwhile."

	^ Lock critical: [ aBlock sourceNode ]
]

{ #category : 'system startup' }
DsBlockCheck class >> startUp: isStarting [

	isStarting ifTrue: [ self forgetSession ]
]

{ #category : 'printing' }
DsBlockCheck class >> textOf: aBlock [
	"Answer the source of the block on one line, or its beginning."

	^ (' ' join: ((self sourceNodeOf: aBlock) formattedCode substrings: {
				    Character cr.
				    Character lf.
				    Character tab.
				    Character space })) contractTo: 80
]

{ #category : 'checking' }
DsBlockCheck >> checked [
	"Answer a block that can be sent, or signal DsNotSendable."

	^ self checkedWith: DsBlockSnapshot new
]

{ #category : 'checking' }
DsBlockCheck >> checkedWith: aSnapshot [
	"As #checked. The snapshot knows the blocks that it has copied already."

	self visit: (self class sourceNodeOf: block).
	^ aSnapshot copyOf: block
]

{ #category : 'private' }
DsBlockCheck >> refuse: aReason [

	DsNotSendable signal: (String streamContents: [ :stream |
				 stream
					 nextPutAll: 'The block ';
					 nextPutAll: (self class textOf: block);
					 nextPutAll: ' of ';
					 print: block compiledBlock method;
					 space;
					 nextPutAll: aReason ])
]

{ #category : 'initialization' }
DsBlockCheck >> setBlock: aBlock [

	block := aBlock.
	declared := #(  )
]

{ #category : 'visiting' }
DsBlockCheck >> visit: aNode [

	aNode isVariable ifTrue: [ ^ self visitVariable: aNode ].
	aNode isReturn ifTrue: [ self refuse: 'returns from its method with ^, and that method does not run in the worker' ].
	aNode isAssignment ifTrue: [ self visitAssignment: aNode ].
	aNode isBlock ifTrue: [ ^ self visitDeclaring: aNode arguments , aNode body temporaries in: aNode body ].
	aNode children do: [ :each | self visit: each ]
]

{ #category : 'visiting' }
DsBlockCheck >> visitAssignment: aNode [

	| name |
	name := aNode variable name.
	(declared includes: name) ifFalse: [
		self refuse: 'assigns ' , name , ', which is defined outside of the block: only the copy in the worker would change' ]
]

{ #category : 'visiting' }
DsBlockCheck >> visitDeclaring: variableNodes in: aNode [

	| before |
	before := declared.
	declared := declared , (variableNodes collect: [ :each | each name ]).
	aNode statements do: [ :each | self visit: each ].
	declared := before
]

{ #category : 'visiting' }
DsBlockCheck >> visitVariable: aNode [

	| name |
	name := aNode name.
	(declared includes: name) ifTrue: [ ^ self ].
	(#( 'self' 'super' 'thisContext' ) includes: name) ifTrue: [
		self refuse: 'uses ' , name , ', which stays in this image. Put what the block needs in a temporary variable first' ].
	aNode isInstanceVariable ifTrue: [
			self refuse:
				'uses the instance variable ' , name , ' of an object that stays in this image. Put its value in a temporary variable first' ]
]
